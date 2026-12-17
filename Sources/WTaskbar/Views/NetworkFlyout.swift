import AppKit

/// Сети по щелчку на значке в области уведомлений, как в Windows 10: текущее подключение,
/// сети Wi-Fi вокруг с кнопкой «Подключиться», внизу — параметры сети и плитка Wi-Fi.
final class NetworkFlyout: Flyout {
    static let shared = NetworkFlyout()
    private let view = NetworkView(frame: NSRect(origin: .zero, size: NetworkView.size))
    private var timer: Timer?

    private init() {
        super.init(size: NetworkView.size, content: view)
    }

    func toggle(on screen: NSScreen?) {
        if isShown { close() } else { show(on: screen, alignRight: true) }
    }

    override func willShow() {
        view.reset()
        NetworkStatus.refresh()
        NetworkStatus.scan()
        // Пока окно открыто, список обновляется, как в Windows.
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { _ in NetworkStatus.scan() }
    }

    override func didClose() {
        timer?.invalidate()
        timer = nil
        view.reset()
    }
}

/// Окно сетей целиком: прокручиваемый список и неподвижный низ.
final class NetworkView: NSView {
    static let size = NSSize(width: 360, height: 480)
    private static let footerHeight: CGFloat = 112

    private let scroll = NSScrollView()
    private let list = NetworkListView()
    private var hoveredTile = false
    private var hoveredLink = false

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.autohidesScrollers = true
        scroll.documentView = list
        addSubview(scroll)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: NetworkStatus.changed, object: nil)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    required init?(coder: NSCoder) { fatalError() }

    /// К состоянию «только что открыли»: ничего не выбрано, поля пусты.
    func reset() {
        list.reset()
        refresh()
    }

    @objc private func refresh() {
        needsLayout = true
        needsDisplay = true
    }

    /// Для `-snapshot`: раскрывает строку сети, как после щелчка по ней.
    func preview(selecting name: String, askingPassword: Bool) {
        list.preview(selecting: name, askingPassword: askingPassword)
    }

    override func layout() {
        super.layout()
        scroll.frame = NSRect(x: 0, y: 0, width: bounds.width, height: bounds.height - Self.footerHeight)
        list.fit(width: scroll.contentSize.width, minHeight: scroll.contentSize.height)
    }

    // MARK: Низ окна

    private var linkRect: NSRect {
        NSRect(x: 16, y: bounds.height - Self.footerHeight + 10, width: bounds.width - 32, height: 20)
    }

    private var tileRect: NSRect {
        NSRect(x: 16, y: bounds.height - 68, width: 88, height: 56)
    }

    override func draw(_ dirtyRect: NSRect) {
        let palette = Theme.skin.calendar
        palette.background.setFill()
        bounds.fill()
        palette.separator.setFill()
        NSRect(x: 0, y: bounds.height - Self.footerHeight, width: bounds.width, height: 1).fill()

        let state = NetworkStatus.state
        NetworkView.text(L.t("Параметры сети и Интернет", "Network & Internet settings"), in: linkRect, size: 13,
                         color: hoveredLink ? palette.text : palette.date)

        guard state.hasWiFi else { return }
        // Плитка Wi-Fi: залита акцентом, пока Wi-Fi включён.
        let tile = tileRect
        (state.wifiOn ? palette.accent : palette.text.withAlphaComponent(hoveredTile ? 0.18 : 0.10)).setFill()
        tile.fill()
        if hoveredTile && state.wifiOn {
            NSColor(white: 1, alpha: 0.12).setFill()
            tile.fill()
        }
        let ink: NSColor = state.wifiOn ? .white : palette.text
        Glyphs.wifi(in: NSRect(x: tile.minX + 8, y: tile.minY + 6, width: 20, height: 20), color: ink, bars: 4, size: 14)
        NetworkView.text("Wi-Fi", in: NSRect(x: tile.minX + 8, y: tile.maxY - 22, width: tile.width - 12, height: 16), size: 12, color: ink)
    }

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let tile = NetworkStatus.state.hasWiFi && tileRect.contains(p)
        let link = linkRect.contains(p)
        if tile != hoveredTile || link != hoveredLink {
            hoveredTile = tile
            hoveredLink = link
            needsDisplay = true
        }
    }

    override func mouseExited(with event: NSEvent) {
        hoveredTile = false
        hoveredLink = false
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if NetworkStatus.state.hasWiFi && tileRect.contains(p) {
            NetworkStatus.setWiFi(on: !NetworkStatus.state.wifiOn)
        } else if linkRect.contains(p) {
            NetworkFlyout.shared.close()
            NetworkStatus.openSettings()
        }
    }

    static func text(_ string: String, in rect: NSRect, size: CGFloat, weight: NSFont.Weight = .regular,
                     color: NSColor, centered: Bool = false, wraps: Bool = false) {
        let style = NSMutableParagraphStyle()
        style.alignment = centered ? .center : .left
        style.lineBreakMode = wraps ? .byWordWrapping : .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [.font: Fonts.ui(size, weight: weight),
                                                    .foregroundColor: color, .paragraphStyle: style]
        string.draw(with: rect, options: wraps ? [.usesLineFragmentOrigin] : [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                    attributes: attrs)
    }

    /// Меню значка: выключатель Wi-Fi и параметры сети macOS.
    static func trayMenu() -> NSMenu {
        let menu = NSMenu.themed()
        let state = NetworkStatus.state
        if state.hasWiFi {
            menu.addItem(.action("Wi-Fi", checked: state.wifiOn) { NetworkStatus.setWiFi(on: !NetworkStatus.state.wifiOn) })
            menu.addItem(.separator())
        }
        menu.addItem(.action(L.t("Параметры сети и Интернет", "Network & Internet settings")) { NetworkStatus.openSettings() })
        return menu
    }
}

/// Список подключений. Выбранная строка раскрывается: кнопка «Подключиться» или «Отключиться»,
/// для защищённой сети без сохранённого пароля — поле ключа безопасности.
final class NetworkListView: NSView, NSTextFieldDelegate {
    private enum Kind: Equatable {
        case wired
        case wifi(NetworkStatus.WiFi)
        /// Сеть, которой нет в списке: скрытая или невидимая без доступа к геолокации.
        case other
        /// Строка-пояснение без действий.
        case message(String)
        /// Пояснение о скрытых именах сетей со ссылкой «Разрешить…».
        case namesHint
    }

    private enum Phase: Equatable {
        case idle
        case password
        case connecting
    }

    private struct Row {
        var kind: Kind
        var frame: NSRect
    }

    private struct Button {
        var rect: NSRect
        var title: String
        var action: () -> Void
    }

    private static let rowHeight: CGFloat = 52
    private static let otherKey = "\u{0}other"

    private var rows: [Row] = []
    private var buttons: [Button] = []
    /// Имя выбранной сети или `otherKey`.
    private var selected: String?
    private var phase = Phase.idle
    private var failure: String?
    private var hoveredRow: Int?
    private var hoveredButton: Int?
    private var width: CGFloat = NetworkView.size.width
    private var minHeight: CGFloat = 0

    private let nameField = NSTextField()
    private let passwordField = NSSecureTextField()

    override var isFlipped: Bool { true }
    /// Забирает ввод у поля, когда оно прячется на время подключения.
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        for field in [nameField, passwordField] {
            field.isBordered = false
            field.drawsBackground = false
            field.focusRingType = .none
            field.delegate = self
            field.cell?.isScrollable = true
            field.cell?.wraps = false
            field.isHidden = true
            addSubview(field)
        }
        nameField.placeholderString = L.t("Имя сети (SSID)", "Network name (SSID)")
        passwordField.placeholderString = L.t("Ключ безопасности сети", "Network security key")
        NotificationCenter.default.addObserver(self, selector: #selector(rebuild), name: NetworkStatus.changed, object: nil)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    required init?(coder: NSCoder) { fatalError() }

    func reset() {
        selected = nil
        phase = .idle
        failure = nil
        nameField.stringValue = ""
        passwordField.stringValue = ""
        // Цвета темы: поле на светлом фоне XP — с тёмным текстом и тёмной кареткой.
        let palette = Theme.skin.calendar
        for field in [nameField, passwordField] {
            field.font = Fonts.ui(13)
            field.textColor = palette.text
            field.appearance = Theme.skin.menuAppearance
        }
        rebuild()
        scroll(.zero)
    }

    func fit(width: CGFloat, minHeight: CGFloat) {
        guard width != self.width || minHeight != self.minHeight else { return }
        self.width = width
        self.minHeight = minHeight
        rebuild()
    }

    // MARK: Строки

    @objc private func rebuild() {
        let state = NetworkStatus.state
        var kinds: [Kind] = []
        if state.link == .wired { kinds.append(.wired) }
        if state.hasWiFi {
            if !state.wifiOn {
                kinds.append(.message(L.t("Wi-Fi выключен", "Wi-Fi is turned off")))
            } else {
                kinds += state.networks.map(Kind.wifi)
                if state.networks.isEmpty {
                    kinds.append(.message(state.scanning ? L.t("Поиск сетей…", "Searching for networks…")
                                                         : L.t("Сети Wi-Fi не найдены", "No Wi-Fi networks found")))
                }
                kinds.append(.other)
                if state.namesHidden { kinds.append(.namesHint) }
            }
        } else if state.link == .none {
            kinds.append(.message(L.t("Нет подключения", "Not connected")))
        }
        // Выбранная сеть пропала из списка — раскрывать нечего.
        if let selected, selected != Self.otherKey, !state.networks.contains(where: { $0.name == selected }) {
            self.selected = nil
            phase = .idle
            failure = nil
        }

        rows = []
        buttons = []
        nameField.isHidden = true
        passwordField.isHidden = true
        var y: CGFloat = 4
        for kind in kinds {
            let height = self.height(of: kind)
            let frame = NSRect(x: 0, y: y, width: width, height: height)
            rows.append(Row(kind: kind, frame: frame))
            if isSelected(kind) { layoutDetails(of: kind, in: frame) }
            y += height
        }
        setFrameSize(NSSize(width: width, height: max(y + 4, minHeight)))
        needsDisplay = true
    }

    private func key(of kind: Kind) -> String? {
        switch kind {
        case .wifi(let wifi): wifi.name
        case .other: Self.otherKey
        default: nil
        }
    }

    private func isSelected(_ kind: Kind) -> Bool {
        guard let selected else { return false }
        return key(of: kind) == selected
    }

    private func height(of kind: Kind) -> CGFloat {
        switch kind {
        case .message: return 44
        case .namesHint: return 92
        case .wired: return Self.rowHeight
        case .wifi, .other:
            guard isSelected(kind) else { return Self.rowHeight }
            switch phase {
            case .connecting: return Self.rowHeight + 34
            case .idle: return Self.rowHeight + 48
            case .password:
                let fields: CGFloat = kind == .other ? 2 : 1
                return Self.rowHeight + fields * 38 + (failure == nil ? 0 : 22) + 48
            }
        }
    }

    /// Кнопки и поля раскрытой строки.
    private func layoutDetails(of kind: Kind, in frame: NSRect) {
        var y = frame.minY + Self.rowHeight
        let left: CGFloat = 60
        let right = frame.maxX - 16
        func button(_ title: String, at index: Int, of count: Int, _ action: @escaping () -> Void) {
            let buttonWidth: CGFloat = 132
            let x = right - CGFloat(count - index) * buttonWidth - CGFloat(count - index - 1) * 8
            buttons.append(Button(rect: NSRect(x: x, y: y + 4, width: buttonWidth, height: 32), title: title, action: action))
        }
        switch phase {
        case .connecting:
            break
        case .idle:
            guard case .wifi(let wifi) = kind else { return }
            if wifi.current {
                button(L.t("Отключиться", "Disconnect"), at: 0, of: 1) { [weak self] in
                    NetworkStatus.disconnect()
                    self?.select(nil)
                }
            } else {
                button(L.t("Подключиться", "Connect"), at: 0, of: 1) { [weak self] in self?.connectPressed(wifi) }
            }
        case .password:
            if kind == .other {
                nameField.frame = NSRect(x: left + 8, y: y + 8, width: right - left - 16, height: 20)
                nameField.isHidden = false
                y += 38
            }
            passwordField.frame = NSRect(x: left + 8, y: y + 8, width: right - left - 16, height: 20)
            passwordField.isHidden = false
            y += 38
            if failure != nil { y += 22 }
            button(L.t("Далее", "Next"), at: 0, of: 2) { [weak self] in self?.submit() }
            button(L.t("Отмена", "Cancel"), at: 1, of: 2) { [weak self] in self?.select(nil) }
        }
    }

    // MARK: Действия

    func preview(selecting name: String, askingPassword: Bool) {
        select(name)
        if askingPassword { askPassword(nil) }
    }

    private func select(_ key: String?) {
        selected = key
        failure = nil
        nameField.stringValue = ""
        passwordField.stringValue = ""
        phase = key == Self.otherKey ? .password : .idle
        rebuild()
        if key == Self.otherKey { window?.makeFirstResponder(nameField) }
    }

    private func connectPressed(_ wifi: NetworkStatus.WiFi) {
        if wifi.secure && !wifi.saved {
            askPassword(nil)
        } else {
            connect(wifi, password: nil)
        }
    }

    private func askPassword(_ message: String?) {
        phase = .password
        failure = message
        passwordField.stringValue = ""
        rebuild()
        window?.makeFirstResponder(selected == Self.otherKey && nameField.stringValue.isEmpty ? nameField : passwordField)
    }

    private func submit() {
        let password = passwordField.stringValue
        if selected == Self.otherKey {
            let name = nameField.stringValue.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else {
                window?.makeFirstResponder(nameField)
                return
            }
            begin()
            NetworkStatus.connect(named: name, password: password) { [weak self] result in
                self?.finish(result, key: Self.otherKey, keepName: name)
            }
        } else if let wifi = NetworkStatus.state.networks.first(where: { $0.name == selected }) {
            guard !password.isEmpty else {
                window?.makeFirstResponder(passwordField)
                return
            }
            connect(wifi, password: password)
        }
    }

    private func connect(_ wifi: NetworkStatus.WiFi, password: String?) {
        begin()
        NetworkStatus.connect(wifi, password: password) { [weak self] result in
            self?.finish(result, key: wifi.name, keepName: nil)
        }
    }

    private func begin() {
        phase = .connecting
        failure = nil
        window?.makeFirstResponder(self)
        rebuild()
    }

    private func finish(_ result: NetworkStatus.ConnectResult, key: String, keepName: String?) {
        // Пока подключались, выбрали другую строку или закрыли окно.
        guard selected == key, phase == .connecting else { return }
        switch result {
        case .connected:
            select(nil)
        case .needsPassword:
            askPassword(nil)
        case .failed(let message):
            askPassword(message)
        }
        if let keepName, phase == .password { nameField.stringValue = keepName }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        if selector == #selector(NSResponder.insertNewline(_:)) {
            if control === nameField && passwordField.stringValue.isEmpty && !passwordField.isHidden {
                window?.makeFirstResponder(passwordField)
            } else {
                submit()
            }
            return true
        }
        return false
    }

    // MARK: Отрисовка

    override func draw(_ dirtyRect: NSRect) {
        let palette = Theme.skin.calendar
        let state = NetworkStatus.state
        for (index, row) in rows.enumerated() where row.frame.intersects(dirtyRect) {
            let frame = row.frame
            let chosen = isSelected(row.kind)
            if chosen {
                palette.text.withAlphaComponent(0.12).setFill()
                frame.fill()
            } else if hoveredRow == index, key(of: row.kind) != nil {
                palette.text.withAlphaComponent(0.07).setFill()
                frame.fill()
            }
            let icon = NSRect(x: 16, y: frame.minY + 10, width: 32, height: 32)
            let titleRect = NSRect(x: 60, y: frame.minY + 8, width: frame.width - 76, height: 20)
            let subtitleRect = NSRect(x: 60, y: frame.minY + 28, width: frame.width - 76, height: 16)
            switch row.kind {
            case .wired:
                Glyphs.wired(in: icon, color: palette.text, size: 22)
                NetworkView.text(L.t("Сеть", "Network"), in: titleRect, size: 14, color: palette.text)
                NetworkView.text(state.online ? L.t("Подключено", "Connected") : L.t("Без доступа к Интернету", "No internet"),
                                 in: subtitleRect, size: 12, color: palette.dim)
            case .wifi(let wifi):
                Glyphs.wifi(in: icon, color: palette.text, bars: wifi.bars, size: 22)
                NetworkView.text(wifi.name, in: titleRect, size: 14, color: palette.text)
                NetworkView.text(subtitle(of: wifi, state: state), in: subtitleRect, size: 12, color: palette.dim)
            case .other:
                Glyphs.wifi(in: icon, color: palette.dim, bars: 4, size: 22)
                NetworkView.text(L.t("Другая сеть…", "Other network…"), in: titleRect, size: 14, color: palette.text)
                NetworkView.text(L.t("Подключение по имени сети", "Connect by network name"), in: subtitleRect, size: 12, color: palette.dim)
            case .message(let message):
                NetworkView.text(message, in: NSRect(x: 16, y: frame.minY + 12, width: frame.width - 32, height: 20),
                                 size: 13, color: palette.dim)
            case .namesHint:
                NetworkView.text(L.t("macOS называет сети вокруг только программам с доступом к геолокации. Без него здесь видны лишь сохранённые сети.",
                                     "macOS reveals nearby network names only to apps with Location access. Without it, only saved networks are listed here."),
                                 in: NSRect(x: 16, y: frame.minY + 10, width: frame.width - 32, height: 52),
                                 size: 12, color: palette.dim, wraps: true)
                NetworkView.text(L.t("Разрешить…", "Allow…"), in: NSRect(x: 16, y: frame.minY + 64, width: frame.width - 32, height: 18),
                                 size: 13, color: hoveredRow == index ? palette.text : palette.date)
            }
            if chosen { drawDetails(of: row, palette: palette) }
        }
        for (index, button) in buttons.enumerated() {
            palette.text.withAlphaComponent(hoveredButton == index ? 0.30 : 0.18).setFill()
            button.rect.fill()
            NetworkView.text(button.title, in: NSRect(x: button.rect.minX, y: button.rect.minY + 7, width: button.rect.width, height: 18),
                             size: 13, color: palette.text, centered: true)
        }
    }

    private func subtitle(of wifi: NetworkStatus.WiFi, state: NetworkStatus.State) -> String {
        let security = wifi.secure ? L.t("защищено", "secured") : L.t("открытая", "open")
        guard wifi.current else {
            return wifi.secure ? L.t("Защищено", "Secured") : L.t("Открытая", "Open")
        }
        if !state.online { return L.t("Без доступа к Интернету, ", "No internet, ") + security }
        return L.t("Подключено, ", "Connected, ") + security
    }

    private func drawDetails(of row: Row, palette: CalendarPalette) {
        var y = row.frame.minY + Self.rowHeight
        switch phase {
        case .idle:
            break
        case .connecting:
            NetworkView.text(L.t("Подключение…", "Connecting…"), in: NSRect(x: 60, y: y + 4, width: row.frame.width - 76, height: 18),
                             size: 13, color: palette.dim)
        case .password:
            for field in [nameField, passwordField] where !field.isHidden {
                let box = field.frame.insetBy(dx: -8, dy: -6)
                palette.text.withAlphaComponent(0.08).setFill()
                box.fill()
                // Поле с курсором — в акцентной рамке.
                (field.currentEditor() != nil ? palette.accent : palette.dim).setStroke()
                let border = NSBezierPath(rect: box.insetBy(dx: 0.5, dy: 0.5))
                border.lineWidth = 1
                border.stroke()
                y = box.maxY
            }
            if let failure {
                NetworkView.text(failure, in: NSRect(x: 60, y: y + 4, width: row.frame.width - 76, height: 16),
                                 size: 12, color: NSColor.systemOrange)
            }
        }
    }

    // MARK: Мышь

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let button = buttons.firstIndex { $0.rect.contains(p) }
        let row = rows.firstIndex { $0.frame.contains(p) }
        if button != hoveredButton || row != hoveredRow {
            hoveredButton = button
            hoveredRow = row
            needsDisplay = true
        }
    }

    override func mouseExited(with event: NSEvent) {
        hoveredButton = nil
        hoveredRow = nil
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if let button = buttons.first(where: { $0.rect.contains(p) }) {
            button.action()
            return
        }
        guard let row = rows.first(where: { $0.frame.contains(p) }) else { return }
        if row.kind == .namesHint {
            NetworkStatus.requestNames()
            return
        }
        guard let key = key(of: row.kind), phase != .connecting else { return }
        // Щелчок по заголовку раскрытой строки сворачивает её, по другой — раскрывает ту.
        if key == selected {
            if p.y < row.frame.minY + Self.rowHeight { select(nil) }
        } else {
            select(key)
        }
    }

    func controlTextDidBeginEditing(_ obj: Notification) { needsDisplay = true }
    func controlTextDidEndEditing(_ obj: Notification) { needsDisplay = true }
}
