import AppKit

/// Свои глифы панели: рисуем сами, графики Microsoft в программе нет.
enum Glyphs {
    /// Кнопка «Пуск»: окно из четырёх створок.
    static func start(in rect: NSRect, color: NSColor, size: CGFloat = 16) {
        let gap: CGFloat = max(1, size * 0.09)
        let pane = (size - gap) / 2
        let origin = NSPoint(x: rect.midX - size / 2, y: rect.midY - size / 2)
        color.setFill()
        for col in 0..<2 {
            for row in 0..<2 {
                NSRect(x: origin.x + CGFloat(col) * (pane + gap),
                       y: origin.y + CGFloat(row) * (pane + gap),
                       width: pane, height: pane).fill()
            }
        }
    }

    /// Лупа ручкой влево вниз, как в поле поиска Windows 10.
    static func search(in rect: NSRect, color: NSColor) {
        let radius: CGFloat = 5.5
        // В перевёрнутом виде «вниз» — это рост y; ручка должна смотреть вниз в обоих случаях.
        let down: CGFloat = NSGraphicsContext.current?.isFlipped == true ? -1 : 1
        let center = NSPoint(x: rect.midX + 2, y: rect.midY + 2 * down)
        color.setStroke()
        let circle = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        circle.lineWidth = 1.2
        circle.stroke()
        let handle = NSBezierPath()
        let d = radius * 0.7071
        handle.move(to: NSPoint(x: center.x - d, y: center.y - d * down))
        handle.line(to: NSPoint(x: center.x - d - 5, y: center.y - (d + 5) * down))
        handle.lineWidth = 1.4
        handle.stroke()
    }

    /// Динамик контуром и волны по громкости: ни одной у тишины, до трёх у громкого звука.
    /// Без звука — крестик вместо волн. Рисунок симметричен по вертикали, перевёрнутость вида не важна.
    static func speaker(in rect: NSRect, color: NSColor, level: Float, muted: Bool, size: CGFloat = 16) {
        let u = size / 16
        let left = rect.midX - 8 * u
        let mid = rect.midY
        color.setStroke()
        let body = NSBezierPath()
        body.move(to: NSPoint(x: left + 0.5 * u, y: mid - 2.5 * u))
        body.line(to: NSPoint(x: left + 3.5 * u, y: mid - 2.5 * u))
        body.line(to: NSPoint(x: left + 7.5 * u, y: mid - 6 * u))
        body.line(to: NSPoint(x: left + 7.5 * u, y: mid + 6 * u))
        body.line(to: NSPoint(x: left + 3.5 * u, y: mid + 2.5 * u))
        body.line(to: NSPoint(x: left + 0.5 * u, y: mid + 2.5 * u))
        body.close()
        body.lineWidth = max(1, u)
        body.lineJoinStyle = .round
        body.stroke()

        let center = NSPoint(x: left + 7.5 * u, y: mid)
        if muted {
            let cross = NSBezierPath()
            let c = NSPoint(x: left + 12.5 * u, y: mid)
            let d = 2.5 * u
            cross.move(to: NSPoint(x: c.x - d, y: c.y - d))
            cross.line(to: NSPoint(x: c.x + d, y: c.y + d))
            cross.move(to: NSPoint(x: c.x - d, y: c.y + d))
            cross.line(to: NSPoint(x: c.x + d, y: c.y - d))
            cross.lineWidth = max(1, u)
            cross.stroke()
            return
        }
        let waves = level <= 0 ? 0 : level < 0.34 ? 1 : level < 0.67 ? 2 : 3
        for wave in 0..<waves {
            let arc = NSBezierPath()
            arc.appendArc(withCenter: center, radius: (2.5 + CGFloat(wave) * 2.5) * u, startAngle: -50, endAngle: 50)
            arc.lineWidth = max(1, u)
            arc.lineCapStyle = .round
            arc.stroke()
        }
    }

    /// Сеть в области уведомлений: веер Wi-Fi по силе сигнала, компьютер на кабеле или глобус
    /// с крестиком, когда подключения нет.
    static func network(in rect: NSRect, color: NSColor, state: NetworkStatus.State, size: CGFloat = 16) {
        if state.link == .wired {
            wired(in: rect, color: color, size: size)
        } else if state.wifiConnected {
            wifi(in: rect, color: color, bars: state.bars, size: size)
        } else {
            offline(in: rect, color: color, size: size)
        }
    }

    /// Веер Wi-Fi: точка и три дуги; деления сверх силы сигнала — блёклые.
    static func wifi(in rect: NSRect, color: NSColor, bars: Int, size: CGFloat = 16) {
        let u = size / 16
        // В перевёрнутом виде «вверх» — это убывание y, а углы отсчитываются в другую сторону.
        let flipped = NSGraphicsContext.current?.isFlipped == true
        let up: CGFloat = flipped ? -1 : 1
        let base = NSPoint(x: rect.midX, y: rect.midY - 5.5 * u * up)
        let faded = color.withAlphaComponent(color.alphaComponent * 0.3)
        (bars >= 1 ? color : faded).setFill()
        NSBezierPath(ovalIn: NSRect(x: base.x - 1.4 * u, y: base.y - 1.4 * u, width: 2.8 * u, height: 2.8 * u)).fill()
        for ring in 0..<3 {
            let arc = NSBezierPath()
            arc.appendArc(withCenter: base, radius: (4.5 + CGFloat(ring) * 3.5) * u,
                          startAngle: flipped ? 225 : 45, endAngle: flipped ? 315 : 135)
            arc.lineWidth = 1.6 * u
            arc.lineCapStyle = .round
            (bars >= ring + 2 ? color : faded).setStroke()
            arc.stroke()
        }
    }

    /// Проводная сеть: монитор на подставке.
    static func wired(in rect: NSRect, color: NSColor, size: CGFloat = 16) {
        let u = size / 16
        let up: CGFloat = NSGraphicsContext.current?.isFlipped == true ? -1 : 1
        color.setStroke()
        let top = rect.midY + 6 * u * up
        let bottom = rect.midY - 2 * u * up
        let screen = NSBezierPath(rect: NSRect(x: rect.midX - 6.5 * u, y: min(top, bottom), width: 13 * u, height: 8 * u))
        screen.lineWidth = 1.3 * u
        screen.lineJoinStyle = .round
        screen.stroke()
        let stand = NSBezierPath()
        stand.move(to: NSPoint(x: rect.midX, y: bottom))
        stand.line(to: NSPoint(x: rect.midX, y: rect.midY - 5 * u * up))
        stand.move(to: NSPoint(x: rect.midX - 4 * u, y: rect.midY - 5 * u * up))
        stand.line(to: NSPoint(x: rect.midX + 4 * u, y: rect.midY - 5 * u * up))
        stand.lineWidth = 1.3 * u
        stand.lineCapStyle = .round
        stand.stroke()
    }

    /// Нет подключения: глобус и крестик в нижнем правом углу.
    static func offline(in rect: NSRect, color: NSColor, size: CGFloat = 16) {
        let u = size / 16
        let up: CGFloat = NSGraphicsContext.current?.isFlipped == true ? -1 : 1
        let center = NSPoint(x: rect.midX - 1.5 * u, y: rect.midY + 1.5 * u * up)
        let radius = 5.5 * u
        color.withAlphaComponent(color.alphaComponent * 0.75).setStroke()
        let globe = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        globe.lineWidth = 1.1 * u
        globe.stroke()
        let lines = NSBezierPath(ovalIn: NSRect(x: center.x - radius * 0.42, y: center.y - radius, width: radius * 0.84, height: radius * 2))
        lines.move(to: NSPoint(x: center.x - radius, y: center.y))
        lines.line(to: NSPoint(x: center.x + radius, y: center.y))
        lines.lineWidth = 0.9 * u
        lines.stroke()
        color.setStroke()
        let mark = NSPoint(x: rect.midX + 5.5 * u, y: rect.midY - 5 * u * up)
        let d = 2.2 * u
        let cross = NSBezierPath()
        cross.move(to: NSPoint(x: mark.x - d, y: mark.y - d))
        cross.line(to: NSPoint(x: mark.x + d, y: mark.y + d))
        cross.move(to: NSPoint(x: mark.x - d, y: mark.y + d))
        cross.line(to: NSPoint(x: mark.x + d, y: mark.y - d))
        cross.lineWidth = 1.5 * u
        cross.lineCapStyle = .round
        cross.stroke()
    }

    /// «Представление задач»: окно в центре и края соседних по бокам.
    static func taskView(in rect: NSRect, color: NSColor) {
        color.setStroke()
        let main = NSRect(x: rect.midX - 6.5, y: rect.midY - 5, width: 13, height: 10)
        let frame = NSBezierPath(rect: main.insetBy(dx: 0.5, dy: 0.5))
        frame.lineWidth = 1
        frame.stroke()
        color.setFill()
        NSRect(x: main.minX - 4, y: main.minY + 1, width: 1, height: main.height - 2).fill()
        NSRect(x: main.maxX + 3, y: main.minY + 1, width: 1, height: main.height - 2).fill()
    }
}
