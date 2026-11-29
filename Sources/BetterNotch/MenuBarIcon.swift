import AppKit

/// betterNotch's own menu bar glyph: a little screen with a notch and a waveform inside.
/// A template image, so macOS tints it for light and dark menu bars.
enum MenuBarIcon {
    static func make() -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: true) { _ in
            NSColor.black.set()
            func rr(_ r: NSRect, _ rad: CGFloat) -> NSBezierPath { NSBezierPath(roundedRect: r, xRadius: rad, yRadius: rad) }

            // the screen
            let screen = rr(NSRect(x: 2, y: 2, width: 18, height: 13.5), 2.6)
            screen.lineWidth = 1.5
            screen.stroke()
            // the notch
            rr(NSRect(x: 8, y: 1.2, width: 6, height: 3), 1.2).fill()
            // the waveform
            for (i, h) in [2.5, 5.0, 3.5, 5.5, 2.8].enumerated() {
                rr(NSRect(x: 5.6 + Double(i) * 2.4, y: 10.2 - h / 2, width: 1.4, height: h), 0.7).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "betterNotch"
        return image
    }
}
