import AppKit
import CoreLocation
import CoreWLAN
import Foundation
import Network
import SystemConfiguration

/// Сетевое подключение для значка в области уведомлений: чем выходим в сеть (Wi-Fi или кабель),
/// сила сигнала, сети Wi-Fi вокруг, подключение к ним.
///
/// macOS отдаёт имена сетей только программам с доступом к геолокации. Без него сети в поиске
/// приходят безымянными, поэтому список собирается иначе: сохранённые сети ищутся прицельно, по
/// имени (оно известно из настроек Wi-Fi), а имя текущей берётся из записи, которую система
/// публикует о подключении. Чужие сети без доступа не видны — к ним ведёт «Другая сеть…».
enum NetworkStatus {
    static let changed = Notification.Name("WTaskbarNetworkChanged")

    /// Чем сейчас выходим в сеть.
    enum Link { case none, wifi, wired }

    struct WiFi: Equatable {
        var name: String
        /// Сила сигнала в делениях значка: от 1 до 4.
        var bars: Int
        var secure: Bool
        /// Сеть есть среди сохранённых в настройках Wi-Fi: пароль система уже знает.
        var saved: Bool
        var current: Bool
        /// Найденная сеть, к которой подключается CoreWLAN; у текущей, взятой не из поиска, её нет.
        fileprivate var network: CWNetwork?

        static func == (a: WiFi, b: WiFi) -> Bool {
            a.name == b.name && a.bars == b.bars && a.secure == b.secure && a.saved == b.saved && a.current == b.current
        }
    }

    enum ConnectResult: Equatable {
        case connected
        /// Сохранённого пароля нет или он не подошёл — нужно ввести.
        case needsPassword
        case failed(String)
    }

    struct State: Equatable {
        var link = Link.none
        /// Есть выход в интернет (маршрут есть, а не просто поднят интерфейс).
        var online = false
        var hasWiFi = false
        var wifiOn = false
        /// Подключены к сети Wi-Fi; имя может быть неизвестно.
        var wifiConnected = false
        var wifiName: String?
        var bars = 0
        var networks: [WiFi] = []
        var scanning = false
        /// Поиск вернул сети без имён: у программы нет доступа к геолокации.
        var namesHidden = false
    }

    private(set) static var state = State()

    private static let queue = DispatchQueue(label: "wtaskbar.network")
    private static let monitor = NWPathMonitor()
    private static var path: NWPath?
    private static let events = EventDelegate()
    private static let location = LocationDelegate()
    private static var timer: Timer?
    private static var demo = false

    // MARK: Наблюдение

    static func startWatching() {
        guard !demo, timer == nil else { return }
        monitor.pathUpdateHandler = { newPath in
            DispatchQueue.main.async {
                path = newPath
                refresh()
            }
        }
        monitor.start(queue: queue)

        let client = CWWiFiClient.shared()
        client.delegate = events
        for event in [CWEventType.ssidDidChange, .linkDidChange, .powerDidChange, .linkQualityDidChange] {
            try? client.startMonitoringEvent(with: event)
        }
        // События о качестве связи приходят не всегда — сила сигнала обновляется и по таймеру.
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { _ in refresh() }
        refresh()
    }

    /// Состояние для `-snapshot`: выдуманные сети — настоящие имена на снимок не попадают.
    static func useDemoState(_ variant: String? = nil) {
        demo = true
        func net(_ name: String, _ bars: Int, secure: Bool = true, saved: Bool = false, current: Bool = false) -> WiFi {
            WiFi(name: name, bars: bars, secure: secure, saved: saved, current: current, network: nil)
        }
        state = State(link: .wifi, online: true, hasWiFi: true, wifiOn: true, wifiConnected: true, wifiName: "Home", bars: 3,
                      networks: [net("Home", 3, saved: true, current: true), net("Office 5G", 4, saved: true),
                                 net("Coffee House", 3, secure: false), net("Guest", 2), net("Neighbour", 1)])
        switch variant {
        case "wired":
            state.link = .wired
            state.wifiConnected = false
            state.wifiName = nil
            state.networks[0].current = false
        case "off":
            state = State(link: .none, online: false, hasWiFi: true, wifiOn: false)
        case "hidden":
            state.namesHidden = true
            state.networks = state.networks.filter(\.saved)
        default:
            break
        }
    }

    /// Быстрое обновление: чем подключены, включён ли Wi-Fi, имя и сигнал текущей сети.
    static func refresh() {
        guard !demo else { return }
        let path = self.path
        queue.async {
            let reading = readInterface()
            DispatchQueue.main.async {
                var next = state
                next.hasWiFi = reading.exists
                next.wifiOn = reading.power
                next.wifiConnected = reading.connected
                next.wifiName = reading.name
                next.bars = reading.connected ? bars(reading.rssi) : 0
                next.online = path?.status == .satisfied
                if path?.usesInterfaceType(.wiredEthernet) == true {
                    next.link = .wired
                } else if reading.connected {
                    next.link = .wifi
                } else {
                    // Иной способ (модем телефона, VPN поверх чего-то) показываем как кабель.
                    next.link = next.online ? .wired : .none
                }
                if !reading.power { next.networks = [] }
                for index in next.networks.indices {
                    let current = reading.connected && next.networks[index].name == reading.name
                    next.networks[index].current = current
                    // У текущей сети в списке тот же сигнал, что на значке: его даёт сам интерфейс.
                    if current { next.networks[index].bars = next.bars }
                }
                publish(next)
            }
        }
    }

    private static func publish(_ next: State) {
        guard next != state else { return }
        state = next
        NotificationCenter.default.post(name: changed, object: nil)
    }

    private struct Reading {
        var exists = false
        var power = false
        var connected = false
        var name: String?
        var rssi = 0
    }

    private static func readInterface() -> Reading {
        guard let wifi = CWWiFiClient.shared().interface() else { return Reading() }
        var reading = Reading(exists: true, power: wifi.powerOn())
        let rssi = wifi.rssiValue()
        // У неподключённого интерфейса сигнала нет: уровень нулевой.
        reading.connected = reading.power && rssi != 0 && wifi.wlanChannel() != nil
        reading.rssi = rssi
        if reading.connected {
            reading.name = wifi.ssid() ?? publishedName(of: wifi.interfaceName)
        }
        return reading
    }

    /// Имя текущей сети из записи системы о подключении: `CWInterface.ssid()` без доступа
    /// к геолокации пуст, а в хранилище конфигурации лежит запись о найденной сети с именем.
    private static func publishedName(of interface: String?) -> String? {
        guard let interface, let store = SCDynamicStoreCreate(nil, "WTaskbar" as CFString, nil, nil),
              let info = SCDynamicStoreCopyValue(store, "State:/Network/Interface/\(interface)/AirPort" as CFString) as? [String: Any]
        else { return nil }
        if let name = info["SSID_STR"] as? String, !name.isEmpty { return name }
        guard let record = info["CachedScanRecord"] as? Data else { return nil }
        let classes: [AnyClass] = [NSDictionary.self, NSArray.self, NSString.self, NSData.self, NSNumber.self, NSDate.self, NSNull.self]
        let object = try? NSKeyedUnarchiver.unarchivedObject(ofClasses: classes, from: record)
        guard let name = (object as? [String: Any])?["SSID_STR"] as? String, !name.isEmpty else { return nil }
        return name
    }

    /// Деления значка по уровню сигнала в дБм.
    private static func bars(_ rssi: Int) -> Int {
        switch rssi {
        case (-55)...: 4
        case (-67)...: 3
        case (-78)...: 2
        default: 1
        }
    }

    // MARK: Поиск сетей

    /// Сети вокруг: полный поиск, а если имена скрыты — прицельный поиск сохранённых сетей.
    static func scan() {
        guard !demo, !state.scanning else { return }
        var next = state
        next.scanning = true
        publish(next)
        queue.async {
            let found = findNetworks()
            DispatchQueue.main.async {
                var next = state
                next.scanning = false
                if let found {
                    next.networks = next.wifiOn ? found.networks : []
                    next.namesHidden = found.namesHidden
                }
                publish(next)
                refresh()
            }
        }
    }

    private static func findNetworks() -> (networks: [WiFi], namesHidden: Bool)? {
        guard let wifi = CWWiFiClient.shared().interface(), wifi.powerOn() else { return ([], false) }
        let profiles = (wifi.configuration()?.networkProfiles.array as? [CWNetworkProfile]) ?? []
        let savedNames = Set(profiles.compactMap(\.ssid))
        let reading = readInterface()

        // Лучшая точка доступа каждой сети: у одной сети их бывает несколько.
        var best: [String: CWNetwork] = [:]
        func take(_ network: CWNetwork, as name: String) {
            if let known = best[name], known.rssiValue >= network.rssiValue { return }
            best[name] = network
        }

        let all = (try? wifi.scanForNetworks(withSSID: nil)) ?? wifi.cachedScanResults() ?? []
        for network in all {
            if let name = network.ssid, !name.isEmpty { take(network, as: name) }
        }
        let namesHidden = best.isEmpty && !all.isEmpty
        if namesHidden {
            // Сохранённых сетей бывают десятки; прицельный поиск каждой — секунды, берём первые.
            for profile in profiles.prefix(12) {
                guard let name = profile.ssid, let data = profile.ssidData,
                      let matches = try? wifi.scanForNetworks(withSSID: data) else { continue }
                for network in matches { take(network, as: name) }
            }
        }

        var networks = best.map { name, network in
            WiFi(name: name, bars: bars(network.rssiValue), secure: !network.supportsSecurity(.none),
                 saved: savedNames.contains(name), current: reading.connected && name == reading.name, network: network)
        }
        // Текущая сеть могла не попасть в поиск — в списке она всё равно первая.
        if reading.connected, let name = reading.name, !networks.contains(where: \.current) {
            networks.append(WiFi(name: name, bars: bars(reading.rssi), secure: wifi.security() != .none,
                                 saved: savedNames.contains(name), current: true, network: nil))
        }
        networks.sort { a, b in
            if a.current != b.current { return a.current }
            if a.bars != b.bars { return a.bars > b.bars }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
        return (networks, namesHidden)
    }

    // MARK: Подключение

    /// Подключает к сети. Без пароля — для открытой сети и для сохранённой (пароль знает система).
    static func connect(_ target: WiFi, password: String?, completion: @escaping (ConnectResult) -> Void) {
        queue.async {
            let result = join(target, password: password)
            DispatchQueue.main.async {
                completion(result)
                refresh()
                scan()
            }
        }
    }

    /// Подключает к сети по имени, которого нет в списке: скрытой или невидимой без доступа к геолокации.
    static func connect(named name: String, password: String?, completion: @escaping (ConnectResult) -> Void) {
        queue.async {
            var result = ConnectResult.failed(L.t("Сеть не найдена", "Network not found"))
            if let wifi = CWWiFiClient.shared().interface(), let data = name.data(using: .utf8),
               let network = (try? wifi.scanForNetworks(withSSID: data))?.max(by: { $0.rssiValue < $1.rssiValue }) {
                let secure = !network.supportsSecurity(.none)
                let target = WiFi(name: name, bars: bars(network.rssiValue), secure: secure, saved: false, current: false, network: network)
                result = secure && (password ?? "").isEmpty ? .needsPassword : join(target, password: password)
            }
            DispatchQueue.main.async {
                completion(result)
                refresh()
                scan()
            }
        }
    }

    private static func join(_ target: WiFi, password: String?) -> ConnectResult {
        guard let wifi = CWWiFiClient.shared().interface() else {
            return .failed(L.t("Нет адаптера Wi-Fi", "No Wi-Fi adapter"))
        }
        let password = (password ?? "").isEmpty ? nil : password
        if target.secure && password == nil {
            // Пароль сохранённой сети CoreWLAN не подставляет и не отдаёт; системная утилита
            // подключает к ней сама. Не вышло — просим пароль.
            guard target.saved, let interface = wifi.interfaceName else { return .needsPassword }
            let output = run("/usr/sbin/networksetup", ["-setairportnetwork", interface, target.name])
            return output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .connected : .needsPassword
        }
        guard let network = target.network else {
            return .failed(L.t("Сеть не найдена", "Network not found"))
        }
        do {
            try wifi.associate(to: network, password: password)
            return .connected
        } catch {
            // -3924 — неверный пароль (kCWInvalidPassphraseErr).
            if (error as NSError).code == -3924 {
                return .failed(L.t("Неверный ключ безопасности сети", "The network security key isn't correct"))
            }
            return .failed(L.t("Не удаётся подключиться к этой сети", "Can't connect to this network"))
        }
    }

    static func disconnect() {
        guard !demo else { return }
        queue.async {
            CWWiFiClient.shared().interface()?.disassociate()
            DispatchQueue.main.async { refresh() }
        }
    }

    static func setWiFi(on: Bool) {
        guard !demo else { return }
        queue.async {
            try? CWWiFiClient.shared().interface()?.setPower(on)
            DispatchQueue.main.async {
                refresh()
                if on { scan() }
            }
        }
    }

    private static func run(_ tool: String, _ arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
        } catch {
            return error.localizedDescription
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }

    // MARK: Имена сетей (доступ к геолокации)

    /// Просит доступ к геолокации, без которого macOS не называет сети вокруг. Если запрос уже
    /// отклонён или служба геолокации выключена целиком — открывает её настройки.
    static func requestNames() {
        queue.async {
            let enabled = CLLocationManager.locationServicesEnabled()
            DispatchQueue.main.async {
                if enabled && location.manager.authorizationStatus == .notDetermined {
                    location.manager.requestWhenInUseAuthorization()
                } else if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }

    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Network-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    private final class EventDelegate: NSObject, CWEventDelegate {
        func ssidDidChangeForWiFiInterface(withName interfaceName: String) { update() }
        func linkDidChangeForWiFiInterface(withName interfaceName: String) { update() }
        func powerStateDidChangeForWiFiInterface(withName interfaceName: String) { update() }
        func linkQualityDidChangeForWiFiInterface(withName interfaceName: String, rssi: Int, transmitRate: Double) { update() }

        private func update() {
            DispatchQueue.main.async { NetworkStatus.refresh() }
        }
    }

    private final class LocationDelegate: NSObject, CLLocationManagerDelegate {
        lazy var manager: CLLocationManager = {
            let manager = CLLocationManager()
            manager.delegate = self
            return manager
        }()

        func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
            DispatchQueue.main.async { NetworkStatus.scan() }
        }
    }
}
