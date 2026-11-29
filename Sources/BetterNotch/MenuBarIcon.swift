import AppKit

/// betterNotch's own menu bar glyph: a little notch with a waveform flowing beneath it,
/// the same idea as the app icon. A template image, so macOS tints it for light and dark menu bars.
enum MenuBarIcon {
    static func make() -> NSImage {
        let size = NSSize(width: 22, height: 18)
        let image = NSImage(size: size, flipped: true) { _ in
            NSColor.black.set()

            // the notch, hanging from the top edge
            let notch = NSBezierPath()
            let nx: CGFloat = 6, nw: CGFloat = 10, nh: CGFloat = 4.6, r: CGFloat = 2
            notch.move(to: NSPoint(x: nx - 1.2, y: 0.6))
            notch.curve(to: NSPoint(x: nx, y: 1.8), controlPoint1: NSPoint(x: nx - 0.2, y: 0.6), controlPoint2: NSPoint(x: nx, y: 0.9))
            notch.line(to: NSPoint(x: nx, y: nh - r))
            notch.curve(to: NSPoint(x: nx + r, y: nh), controlPoint1: NSPoint(x: nx, y: nh - 0.9), controlPoint2: NSPoint(x: nx + 0.9, y: nh))
            notch.line(to: NSPoint(x: nx + nw - r, y: nh))
            notch.curve(to: NSPoint(x: nx + nw, y: nh - r), controlPoint1: NSPoint(x: nx + nw - 0.9, y: nh), controlPoint2: NSPoint(x: nx + nw, y: nh - 0.9))
            notch.line(to: NSPoint(x: nx + nw, y: 1.8))
            notch.curve(to: NSPoint(x: nx + nw + 1.2, y: 0.6), controlPoint1: NSPoint(x: nx + nw, y: 0.9), controlPoint2: NSPoint(x: nx + nw + 0.2, y: 0.6))
            notch.close()
            notch.fill()

            // the waveform
            let wave = NSBezierPath()
            wave.lineWidth = 1.8
            wave.lineCapStyle = .round
            wave.lineJoinStyle = .round
            let steps = 60
            for i in 0...steps {
                let u = Double(i) / Double(steps)
                let env = sin(u * .pi)
                let y = 11.6 + (sin(u * 2 * .pi * 2.15) * 0.62 + sin(u * 2 * .pi * 4.6) * 0.38) * 4.6 * env
                let p = NSPoint(x: 2 + 18 * u, y: y)
                i == 0 ? wave.move(to: p) : wave.line(to: p)
            }
            wave.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "betterNotch"
        return image
    }
}
