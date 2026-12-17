import AppKit

/// `WTaskbar -dumpNetwork <файл>`: пишет, что панель знает о сети — чем подключены, имя и сигнал
/// текущей сети, найденные сети Wi-Fi, — и выходит. Только читает: ни к чему не подключается.
enum DumpNetwork {
    static var path: String? {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "-dumpNetwork"), index + 1 < args.count else { return nil }
        return args[index + 1]
    }

    static func run(into path: String) {
        NetworkStatus.startWatching()
        let started = Date()
        var scanned = false
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            let state = NetworkStatus.state
            if !scanned {
                // Первое чтение интерфейса — до поиска: поиск занимает ту же очередь.
                guard Date().timeIntervalSince(started) > 1 else { return }
                scanned = true
                NetworkStatus.scan()
                return
            }
            guard !state.scanning || Date().timeIntervalSince(started) > 60 else { return }
            var out = "link=\(state.link) online=\(state.online) hasWiFi=\(state.hasWiFi) wifiOn=\(state.wifiOn) "
            out += "wifiConnected=\(state.wifiConnected) wifiName=\(state.wifiName ?? "nil") bars=\(state.bars) "
            out += "namesHidden=\(state.namesHidden) scanning=\(state.scanning) seconds=\(Int(Date().timeIntervalSince(started)))\n"
            for network in state.networks {
                out += "\(network.name) | bars=\(network.bars) secure=\(network.secure) saved=\(network.saved) current=\(network.current)\n"
            }
            try? out.write(toFile: path, atomically: true, encoding: .utf8)
            exit(0)
        }
    }
}
