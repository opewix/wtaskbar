import AppKit
import ServiceManagement

/// «Параметры панели задач» — по образцу одноимённой страницы Windows 10.
/// Каждый переключатель сразу пишет в `Settings`, панель перестраивается на лету.
final class OptionsWindow: NSObject, NSWindowDelegate {
    static let shared = OptionsWindow()

    private var window: NSWindow?
    private var handlers: [ControlHandler] = []
    /// Элементы, доступность которых зависит от других настроек.
    private var widthRow: NSView?
    /// Что было только в Windows 10: в XP и Vista эти настройки недоступны.
    private var modernOnly: [NSView] = []
    private var buttonsOnRow: NSView?
    private var accessRow: NSView?
    /// Страницы вкладок и их переключатель; номер выбранной переживает перестройку окна.
    private var pageViews: [NSView] = []
    private var switcher: NSSegmentedControl?
    private var selectedPage = 0

    func show() {
        Flyouts.closeAll()
        let window = self.window ?? makeWindow()
        self.window = window
        rebuild()
        NSApp.activate(ignoringOtherApps: true)
        if !window.isVisible { window.center() }
        window.makeKeyAndOrderFront(nil)
    }

    /// Содержимое окна без показа на экране — для `-snapshot`: `draw` получает окно с каждой
    /// вкладкой по очереди (номер с единицы).
    func snapshot(_ draw: (_ tab: Int, _ view: NSView) -> Void) {
        window = makeWindow()
        rebuild()
        guard let content = window?.contentView else { return }
        for index in pageViews.indices {
            select(index)
            draw(index + 1, content)
        }
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 600),
                              styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = L.t("Параметры панели задач", "Taskbar settings")
        window.isReleasedWhenClosed = false
        window.delegate = self
        return window
    }

    /// Состояние «Универсального доступа» могло поменяться, пока окно было в фоне.
    func windowDidBecomeKey(_ notification: Notification) {
        rebuild()
    }

    // MARK: Содержимое

    private func rebuild() {
        guard let window else { return }
        handlers = []
        modernOnly = []
        func modern<V: NSView>(_ view: V) -> V {
            modernOnly.append(view)
            return view
        }
        // Настроек больше, чем входит в окно по высоте экрана ноутбука, — они разложены по вкладкам.
        func page() -> NSStackView {
            let stack = NSStackView()
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 10
            stack.edgeInsets = NSEdgeInsets(top: 16, left: 20, bottom: 20, right: 20)
            return stack
        }

        // MARK: Оформление

        let look = page()
        look.addArrangedSubview(row(L.t("Тема:", "Theme:"),
                                    popup(ThemeKind.allCases, Settings.theme, \.title) { [weak self] in
                                        Settings.theme = $0
                                        // У каждой темы свой масштаб — показываем его. Не прямо из
                                        // обработчика: перестройка окна освобождает и его самого.
                                        DispatchQueue.main.async { self?.rebuild() }
                                    }))
        let scaleLabel = NSTextField(labelWithString: "")
        let scaleSlider = NSSlider(value: Settings.scale * 100, minValue: 70, maxValue: 200, target: nil, action: nil)
        scaleSlider.numberOfTickMarks = 14 // шаг 10 %
        scaleSlider.allowsTickMarkValuesOnly = true
        scaleSlider.widthAnchor.constraint(equalToConstant: 180).isActive = true
        func showScale() { scaleLabel.stringValue = "\(Int(scaleSlider.doubleValue.rounded())) %" }
        showScale()
        bind(scaleSlider) {
            let value = scaleSlider.doubleValue.rounded() / 100
            showScale()
            if value != Settings.scale { Settings.scale = value }
        }
        look.addArrangedSubview(row(L.t("Масштаб:", "Scale:"), scaleSlider, scaleLabel))
        look.addArrangedSubview(note(L.t(
            "В XP и Vista у запущенных программ всегда есть подписи, а закреплённые показываются значками, как в «Быстром запуске». Поиска, «Представления задач» и даты под часами там не было.",
            "In XP and Vista running apps always have labels and pinned ones are shown as Quick Launch icons. There was no search, Task View or date under the clock.")))
        look.addArrangedSubview(modern(checkbox(L.t("Использовать маленькие кнопки панели задач", "Use small taskbar buttons"),
                                                Settings.smallButtons) { Settings.smallButtons = $0 }))
        let compactnessLabel = NSTextField(labelWithString: "")
        let compactnessSlider = NSSlider(value: Settings.taskbarCompactness, minValue: 0, maxValue: 100,
                                         target: nil, action: nil)
        compactnessSlider.numberOfTickMarks = 11
        compactnessSlider.allowsTickMarkValuesOnly = true
        compactnessSlider.widthAnchor.constraint(equalToConstant: 180).isActive = true
        func showCompactness() { compactnessLabel.stringValue = "\(Int(compactnessSlider.doubleValue)) %" }
        showCompactness()
        bind(compactnessSlider) {
            Settings.taskbarCompactness = compactnessSlider.doubleValue
            showCompactness()
        }
        look.addArrangedSubview(row(L.t("Компактность панели:", "Taskbar compactness:"),
                                    compactnessSlider, compactnessLabel))
        look.addArrangedSubview(note(L.t("0 % — интервалы и отступы темы по умолчанию; 100 % — минимальные.",
                                         "0% keeps the theme defaults; 100% uses the smallest gaps and padding.")))
        look.addArrangedSubview(checkbox(L.t("Шрифт как в Windows (Tahoma или Segoe UI, если установлен)",
                                             "Windows-style font (Tahoma, or Segoe UI if installed)"),
                                         Settings.windowsFont) { Settings.windowsFont = $0 })
        let labelFontSizeLabel = NSTextField(labelWithString: "")
        let labelFontSizeSlider = NSSlider(value: Settings.windowLabelFontSize, minValue: 8, maxValue: 20,
                                           target: nil, action: nil)
        labelFontSizeSlider.numberOfTickMarks = 13
        labelFontSizeSlider.allowsTickMarkValuesOnly = true
        labelFontSizeSlider.widthAnchor.constraint(equalToConstant: 180).isActive = true
        func showLabelFontSize() { labelFontSizeLabel.stringValue = "\(Int(labelFontSizeSlider.doubleValue)) pt" }
        showLabelFontSize()
        bind(labelFontSizeSlider) {
            Settings.windowLabelFontSize = labelFontSizeSlider.doubleValue
            showLabelFontSize()
        }
        look.addArrangedSubview(row(L.t("Размер шрифта подписи окна:", "Window label font size:"),
                                    labelFontSizeSlider, labelFontSizeLabel))

        // MARK: Панель задач

        let bar = page()
        bar.addArrangedSubview(checkbox(L.t("Развёрнутые окна не заходят под панель задач", "Keep maximized windows above the taskbar"),
                                        Settings.fitMaximized) { Settings.fitMaximized = $0 })
        bar.addArrangedSubview(checkbox(L.t("Автоматически скрывать панель задач", "Automatically hide the taskbar"),
                                        Settings.autoHide) { Settings.autoHide = $0 })
        bar.addArrangedSubview(row(L.t("Группировать кнопки на панели задач:", "Combine taskbar buttons:"),
                                   popup(CombineMode.allCases, Settings.combine, \.title) { [weak self] in
                                       Settings.combine = $0
                                       self?.updateEnabled()
                                   }))
        let widthLabel = NSTextField(labelWithString: "")
        let slider = NSSlider(value: Settings.maxButtonWidth, minValue: 100, maxValue: 320, target: nil, action: nil)
        slider.widthAnchor.constraint(equalToConstant: 180).isActive = true
        func showWidth() { widthLabel.stringValue = "\(Int(slider.doubleValue)) pt" }
        showWidth()
        bind(slider) {
            Settings.maxButtonWidth = slider.doubleValue.rounded()
            showWidth()
        }
        let widthRow = row(L.t("Ширина кнопки с подписью:", "Labeled button width:"), slider, widthLabel)
        self.widthRow = widthRow
        bar.addArrangedSubview(widthRow)
        bar.addArrangedSubview(checkbox(L.t("Только окна текущего рабочего стола", "Only windows on the current desktop"),
                                        Settings.currentDesktopOnly) { Settings.currentDesktopOnly = $0 })
        bar.addArrangedSubview(row(L.t("Щелчок по активной программе:", "Clicking the active app:"),
                                   popup(ActiveClick.allCases, Settings.activeClick, \.title) { Settings.activeClick = $0 }))
        bar.addArrangedSubview(row(L.t("Щелчок колёсиком по кнопке:", "Middle-clicking a taskbar button:"),
                                   popup(MiddleClickAction.allCases, Settings.middleClick, \.title) { Settings.middleClick = $0 }))

        bar.addArrangedSubview(header(L.t("Несколько дисплеев", "Multiple displays")))
        bar.addArrangedSubview(checkbox(L.t("Показать панель задач на всех дисплеях", "Show taskbar on all displays"),
                                        Settings.allDisplays) { [weak self] in
            Settings.allDisplays = $0
            self?.updateEnabled()
        })
        let buttonsOnRow = row(L.t("Показать кнопки панели задач:", "Show taskbar buttons on:"),
                               popup(ButtonsOn.allCases, Settings.buttonsOn, \.title) { Settings.buttonsOn = $0 })
        self.buttonsOnRow = buttonsOnRow
        bar.addArrangedSubview(buttonsOnRow)

        // MARK: Кнопки и область уведомлений

        let buttons = page()
        buttons.addArrangedSubview(modern(row(L.t("Поиск:", "Search:"),
                                              popup(SearchMode.allCases, Settings.search, \.title) { Settings.search = $0 })))
        buttons.addArrangedSubview(modern(checkbox(L.t("Показать кнопку «Представление задач»", "Show Task View button"),
                                                   Settings.showTaskView) { Settings.showTaskView = $0 }))
        buttons.addArrangedSubview(checkbox(L.t("Показать кнопку «Пуск»", "Show Start button"),
                                            Settings.showStartButton) { Settings.showStartButton = $0 })
        buttons.addArrangedSubview(checkbox(L.t("Показывать индикатор раскладки клавиатуры", "Show keyboard layout indicator"),
                                            Settings.showLanguage) { Settings.showLanguage = $0 })
        buttons.addArrangedSubview(checkbox(L.t("Показывать регулятор громкости", "Show the volume control"),
                                            Settings.showVolume) { Settings.showVolume = $0 })
        buttons.addArrangedSubview(checkbox(L.t("Показывать значок сети", "Show the network icon"),
                                            Settings.showNetwork) { Settings.showNetwork = $0 })
        buttons.addArrangedSubview(checkbox(L.t("Показывать часы", "Show the clock"),
                                            Settings.showClock) { Settings.showClock = $0 })
        buttons.addArrangedSubview(modern(checkbox(L.t("Показывать дату под часами", "Show the date under the clock"),
                                                   Settings.showDate) { Settings.showDate = $0 }))
        buttons.addArrangedSubview(checkbox(L.t("Показывать секунды", "Show seconds"),
                                            Settings.showSeconds) { Settings.showSeconds = $0 })
        buttons.addArrangedSubview(checkbox(L.t("Показать кнопку «Свернуть все окна»", "Show desktop button"),
                                            Settings.showDesktopButton) { Settings.showDesktopButton = $0 })
        buttons.addArrangedSubview(row(L.t("Расположение кнопки «Свернуть все окна»:", "Show desktop button position:"),
                                       popup(DesktopButtonPosition.allCases, Settings.desktopButtonPosition, \.title) {
                                           Settings.desktopButtonPosition = $0
                                       }))
        let desktopButtonWidthLabel = NSTextField(labelWithString: "")
        let desktopButtonWidthSlider = NSSlider(value: Settings.desktopButtonWidth, minValue: 2, maxValue: 20,
                                                target: nil, action: nil)
        desktopButtonWidthSlider.numberOfTickMarks = 19
        desktopButtonWidthSlider.allowsTickMarkValuesOnly = true
        desktopButtonWidthSlider.widthAnchor.constraint(equalToConstant: 180).isActive = true
        func showDesktopButtonWidth() {
            desktopButtonWidthLabel.stringValue = "\(Int(desktopButtonWidthSlider.doubleValue)) pt"
        }
        showDesktopButtonWidth()
        bind(desktopButtonWidthSlider) {
            Settings.desktopButtonWidth = desktopButtonWidthSlider.doubleValue
            showDesktopButtonWidth()
        }
        buttons.addArrangedSubview(row(L.t("Ширина кнопки «Свернуть все окна»:", "Show desktop button width:"),
                                       desktopButtonWidthSlider, desktopButtonWidthLabel))

        // MARK: Система

        let system = page()
        system.addArrangedSubview(checkbox(L.t("Скрывать Dock", "Hide the Dock"), Settings.hideDock) { Settings.hideDock = $0 })
        let pin = checkbox(L.t("Не сдвигать панель при переключении рабочих столов", "Keep the taskbar still when switching desktops"),
                           Settings.pinToAllSpaces) { Settings.pinToAllSpaces = $0 }
        pin.isEnabled = SpacePin.isAvailable
        system.addArrangedSubview(pin)
        let login = SMAppService.mainApp
        system.addArrangedSubview(checkbox(L.t("Запускать при входе в систему", "Start at login"), login.status == .enabled) { on in
            if on { try? login.register() } else { try? login.unregister() }
        })
        system.addArrangedSubview(checkbox(L.t("Открывать «Пуск» по ⌃Esc", "Open Start with ⌃Esc"),
                                           Settings.startHotKey) { Settings.startHotKey = $0 })

        let trusted = WindowList.isTrusted
        let status = NSTextField(labelWithString: trusted ? L.t("Доступ к окнам разрешён", "Window access granted")
                                                          : L.t("Доступ к окнам не разрешён", "Window access not granted"))
        status.textColor = trusted ? .secondaryLabelColor : .systemOrange
        let access = NSButton(title: L.t("Разрешить…", "Allow…"), target: nil, action: nil)
        bind(access) { WindowList.requestAccess() }
        let reset = NSButton(title: L.t("Запросить заново", "Ask again"), target: nil, action: nil)
        bind(reset) { WindowList.resetAccess() }
        access.isHidden = trusted
        reset.isHidden = trusted
        let accessRow = NSStackView(views: [status, access, reset])
        accessRow.spacing = 8
        self.accessRow = accessRow
        system.addArrangedSubview(accessRow)
        system.addArrangedSubview(note(L.t(
            "Нужен для кнопок отдельных окон, «стопки», меню окон и кнопок по дисплеям. Без него — одна кнопка на программу.",
            "Needed for per-window buttons, the stacked look, the window list and per-display buttons. Without it, one button per app.")))
        if !trusted {
            system.addArrangedSubview(note(L.t(
                "WTaskbar в списке «Универсального доступа» уже включена, а доступа нет? Значит, разрешение выдано прошлой сборке. Нажмите «Запросить заново»: старая запись удалится, и macOS спросит снова.",
                "WTaskbar is already switched on in the Accessibility list but access isn't granted? The permission belongs to a previous build. Click “Ask again”: the old entry is removed and macOS asks again.")))
        }
        if let version = Self.versionText { system.addArrangedSubview(note(version)) }

        // MARK: Вкладки

        let pages = [(L.t("Оформление", "Appearance"), look),
                     (L.t("Панель задач", "Taskbar"), bar),
                     (L.t("Кнопки и уведомления", "Buttons and notification area"), buttons),
                     (L.t("Система", "System"), system)]
        // Вкладки — сегментный переключатель над рамкой со страницами, а не `NSTabView`: его ярлыки
        // не попадают в снимок окна вне экрана (`-snapshot`), а ползунок, отключённый на ещё не
        // показанной вкладке, рисуется со съехавшим бегунком. Здесь все страницы сразу в окне,
        // лишние скрыты.
        let switcher = NSSegmentedControl(labels: pages.map(\.0), trackingMode: .selectOne, target: nil, action: nil)
        switcher.sizeToFit()
        // Размер окна один на все вкладки — по самой широкой и самой высокой: при переходе оно не прыгает.
        let fitting = pages.map(\.1.fittingSize)
        let content = NSSize(width: max(fitting.map(\.width).max() ?? 0, switcher.frame.width),
                             height: fitting.map(\.height).max() ?? 0)
        let margin: CGFloat = 12
        let gap: CGFloat = 8
        let box = NSBox()
        box.titlePosition = .noTitle
        box.contentViewMargins = .zero
        box.setFrameFromContentFrame(NSRect(origin: .zero, size: content))
        box.setFrameOrigin(NSPoint(x: margin, y: margin))
        pageViews = pages.map { _, stack in
            stack.frame = NSRect(x: 0, y: 0, width: content.width, height: stack.fittingSize.height)
            let holder = FlippedView(frame: NSRect(origin: .zero, size: content))
            holder.addSubview(stack)
            box.addSubview(holder)
            return holder
        }
        // Размер запоминаем до передачи окну: окно сразу растягивает содержимое под себя.
        let size = NSSize(width: box.frame.width + margin * 2,
                          height: box.frame.maxY + gap + switcher.frame.height + margin)
        switcher.setFrameOrigin(NSPoint(x: ((size.width - switcher.frame.width) / 2).rounded(), y: box.frame.maxY + gap))
        bind(switcher) { [weak self, weak switcher] in
            guard let switcher else { return }
            self?.select(switcher.selectedSegment)
        }
        let root = NSView(frame: NSRect(origin: .zero, size: size))
        root.addSubview(box)
        root.addSubview(switcher)
        self.switcher = switcher
        window.contentView = root
        window.setContentSize(size)
        // Окно перестраивается при каждом возврате в него и при смене темы — вкладка остаётся той же.
        select(selectedPage)
        updateEnabled()
    }

    private func select(_ index: Int) {
        guard pageViews.indices.contains(index) else { return }
        selectedPage = index
        switcher?.selectedSegment = index
        for (number, page) in pageViews.enumerated() { page.isHidden = number != index }
    }

    /// Вне пакета программы (сборка разработчика, `-snapshot`) версии нет — строки тоже нет.
    private static var versionText: String? {
        let info = Bundle.main.infoDictionary ?? [:]
        guard let version = info["CFBundleShortVersionString"] as? String else { return nil }
        var text = "WTaskbar " + version
        if let date = info["WTaskbarBuildDate"] as? String {
            text += L.t(" · сборка ", " · build ") + date
        }
        return text
    }

    private func updateEnabled() {
        setEnabled(widthRow, Settings.combine != .always || Settings.theme != .win10)
        setEnabled(buttonsOnRow, Settings.allDisplays && NSScreen.screens.count > 1)
        modernOnly.forEach { setEnabled($0, Settings.theme == .win10) }
    }

    // MARK: Элементы

    private func header(_ text: String) -> NSView {
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.systemFont(ofSize: 15, weight: .semibold)
        let box = NSStackView(views: [label])
        box.edgeInsets = NSEdgeInsets(top: 8, left: 0, bottom: 0, right: 0)
        return box
    }

    private func note(_ text: String) -> NSView {
        let label = NSTextField(wrappingLabelWithString: text)
        label.textColor = .secondaryLabelColor
        label.font = NSFont.systemFont(ofSize: 11)
        label.preferredMaxLayoutWidth = 540
        return label
    }

    private func checkbox(_ title: String, _ value: Bool, _ set: @escaping (Bool) -> Void) -> NSButton {
        let button = NSButton(checkboxWithTitle: title, target: nil, action: nil)
        button.state = value ? .on : .off
        bind(button) { set(button.state == .on) }
        return button
    }

    private func popup<T: Equatable>(_ cases: [T], _ value: T, _ title: KeyPath<T, String>, _ set: @escaping (T) -> Void) -> NSPopUpButton {
        let popup = NSPopUpButton(frame: .zero, pullsDown: false)
        popup.addItems(withTitles: cases.map { $0[keyPath: title] })
        popup.selectItem(at: cases.firstIndex(of: value) ?? 0)
        bind(popup) { set(cases[max(0, popup.indexOfSelectedItem)]) }
        return popup
    }

    private func row(_ title: String, _ controls: NSView...) -> NSView {
        let label = NSTextField(labelWithString: title)
        let row = NSStackView(views: [label] + controls)
        row.spacing = 8
        return row
    }

    private func setEnabled(_ view: NSView?, _ enabled: Bool) {
        guard let view else { return }
        (view as? NSControl)?.isEnabled = enabled
        for sub in view.subviews {
            (sub as? NSControl)?.isEnabled = enabled
            if let label = sub as? NSTextField, !label.isEditable {
                label.textColor = enabled ? .labelColor : .disabledControlTextColor
            }
        }
    }

    private func bind(_ control: NSControl, _ action: @escaping () -> Void) {
        let handler = ControlHandler(action)
        control.target = handler
        control.action = #selector(ControlHandler.fire)
        handlers.append(handler)
    }
}

/// Страница вкладки: отсчёт сверху — настройки короткой вкладки стоят у верха, а не у низа.
private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

private final class ControlHandler: NSObject {
    private let action: () -> Void
    init(_ action: @escaping () -> Void) { self.action = action }
    @objc func fire() { action() }
}

// MARK: Подписи вариантов

extension ThemeKind {
    var title: String {
        switch self {
        case .win10: "Windows 10"
        case .vista: "Windows Vista"
        case .xp: "Windows XP"
        }
    }
}

extension CombineMode {
    var title: String {
        switch self {
        case .always: L.t("Всегда, скрывать метки", "Always, hide labels")
        case .whenFull: L.t("При заполнении панели задач", "When taskbar is full")
        case .never: L.t("Никогда", "Never")
        }
    }
}

extension SearchMode {
    var title: String {
        switch self {
        case .hidden: L.t("Скрыто", "Hidden")
        case .icon: L.t("Показать значок поиска", "Show search icon")
        case .box: L.t("Показать поле поиска", "Show search box")
        }
    }
}

extension ButtonsOn {
    var title: String {
        switch self {
        case .all: L.t("На всех панелях задач", "All taskbars")
        case .mainAndOpen: L.t("На главной панели и панели, где открыто окно", "Main taskbar and taskbar where window is open")
        case .whereOpen: L.t("На панели, где открыто окно", "Taskbar where window is open")
        }
    }
}

extension DesktopButtonPosition {
    var title: String {
        switch self {
        case .left: L.t("Слева", "Left")
        case .right: L.t("Справа", "Right")
        case .displayLayout: L.t("По расположению дисплеев", "Follow display layout")
        }
    }
}

extension ActiveClick {
    var title: String {
        switch self {
        case .hide: L.t("Скрыть программу", "Hide the app")
        case .minimize: L.t("Свернуть окно", "Minimize the window")
        case .nothing: L.t("Ничего не делать", "Do nothing")
        }
    }
}

extension MiddleClickAction {
    var title: String {
        switch self {
        case .newWindow: L.t("Открыть новое окно", "Open a new window")
        case .closeWindow: L.t("Закрыть окно", "Close the window")
        }
    }
}
