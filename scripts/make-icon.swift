// Renders the betterNotch app icon (1024×1024 PNG). Usage: swift make-icon.swift out.png [variant]
// The shipped icon is "b" (glossy black, notch, glowing waveform). "a" (aluminum) and "c" (vivid)
// are the alternative concepts, kept for reference.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let variant = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "b"
let size = 1024
let cs = CGColorSpace(name: CGColorSpace.displayP3)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.translateBy(x: 0, y: CGFloat(size)); ctx.scaleBy(x: 1, y: -1)

func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(colorSpace: cs, components: [r, g, b, a])! }
func grad(_ cols: [CGColor], _ locs: [CGFloat]) -> CGGradient { CGGradient(colorsSpace: cs, colors: cols as CFArray, locations: locs)! }
let ext: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

func squircle(_ r: CGRect) -> CGPath {
    let p = CGMutablePath(); let n = 5.0
    for i in 0...720 {
        let t = Double(i) / 720 * 2 * .pi, ct = cos(t), st = sin(t)
        let x = Double(r.midX) + Double(r.width / 2) * (ct < 0 ? -1 : 1) * pow(abs(ct), 2 / n)
        let y = Double(r.midY) + Double(r.height / 2) * (st < 0 ? -1 : 1) * pow(abs(st), 2 / n)
        i == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
    }
    p.closeSubpath(); return p
}
func notchPath(cx: CGFloat, top: CGFloat, w: CGFloat, h: CGFloat, ear: CGFloat, r: CGFloat) -> CGPath {
    let x = cx - w / 2, p = CGMutablePath()
    p.move(to: CGPoint(x: x - ear, y: top))
    p.addQuadCurve(to: CGPoint(x: x, y: top + ear), control: CGPoint(x: x, y: top))
    p.addLine(to: CGPoint(x: x, y: top + h - r))
    p.addQuadCurve(to: CGPoint(x: x + r, y: top + h), control: CGPoint(x: x, y: top + h))
    p.addLine(to: CGPoint(x: x + w - r, y: top + h))
    p.addQuadCurve(to: CGPoint(x: x + w, y: top + h - r), control: CGPoint(x: x + w, y: top + h))
    p.addLine(to: CGPoint(x: x + w, y: top + ear))
    p.addQuadCurve(to: CGPoint(x: x + w + ear, y: top), control: CGPoint(x: x + w, y: top))
    p.closeSubpath(); return p
}
func gradientFill(_ path: CGPath, _ g: CGGradient, from: CGPoint, to: CGPoint, glow: CGColor? = nil, blur: CGFloat = 0) {
    ctx.saveGState()
    if let glow { ctx.setShadow(offset: .zero, blur: blur, color: glow) }
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.addPath(path); ctx.clip()
    ctx.drawLinearGradient(g, start: from, end: to, options: ext)
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}
func bars(_ heights: [CGFloat], cx: CGFloat, cy: CGFloat, w: CGFloat, gap: CGFloat, maxH: CGFloat) -> (CGPath, CGFloat, CGFloat) {
    let total = CGFloat(heights.count) * w + CGFloat(heights.count - 1) * gap
    let x0 = cx - total / 2, p = CGMutablePath()
    for (i, h) in heights.enumerated() {
        let bh = max(w, h * maxH)
        p.addPath(CGPath(roundedRect: CGRect(x: x0 + CGFloat(i) * (w + gap), y: cy - bh / 2, width: w, height: bh),
                         cornerWidth: w / 2, cornerHeight: w / 2, transform: nil))
    }
    return (p, x0, x0 + total)
}

let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let shape = squircle(tile)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 12), blur: 28, color: c(0, 0, 0, 0.4))
ctx.addPath(shape); ctx.setFillColor(c(0.1, 0.1, 0.1)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState(); ctx.addPath(shape); ctx.clip()

let rainbow = grad([c(1, 0.36, 0.6), c(0.68, 0.42, 1), c(0.25, 0.82, 1)], [0, 0.5, 1])

switch variant {
case "a":
    // Aluminum lid with a black display
    ctx.drawLinearGradient(grad([c(0.93, 0.93, 0.95), c(0.78, 0.79, 0.82), c(0.66, 0.67, 0.7)], [0, 0.55, 1]),
                           start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 924), options: ext)
    let screen = CGRect(x: 156, y: 156, width: 712, height: 560)
    let screenPath = CGPath(roundedRect: screen, cornerWidth: 70, cornerHeight: 70, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 4), blur: 10, color: c(0, 0, 0, 0.35))
    ctx.addPath(screenPath); ctx.setFillColor(c(0, 0, 0)); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState(); ctx.addPath(screenPath); ctx.clip()
    ctx.drawLinearGradient(grad([c(0.14, 0.12, 0.22), c(0.03, 0.03, 0.06)], [0, 1]),
                           start: CGPoint(x: 0, y: screen.minY), end: CGPoint(x: 0, y: screen.maxY), options: ext)
    ctx.drawRadialGradient(grad([c(0.6, 0.35, 1, 0.55), c(0.6, 0.35, 1, 0)], [0, 1]),
                           startCenter: CGPoint(x: 512, y: 470), startRadius: 0, endCenter: CGPoint(x: 512, y: 470), endRadius: 330, options: [])
    ctx.restoreGState()
    let notch = notchPath(cx: 512, top: screen.minY, w: 210, h: 66, ear: 14, r: 24)
    ctx.addPath(notch); ctx.setFillColor(c(0, 0, 0)); ctx.fillPath()
    let (b, x0, x1) = bars([0.35, 0.62, 0.9, 1.0, 0.72, 0.95, 0.58, 0.3], cx: 512, cy: 470, w: 36, gap: 22, maxH: 230)
    gradientFill(b, rainbow, from: CGPoint(x: x0, y: 0), to: CGPoint(x: x1, y: 0), glow: c(0.65, 0.4, 1, 1), blur: 40)
    gradientFill(b, rainbow, from: CGPoint(x: x0, y: 0), to: CGPoint(x: x1, y: 0))
    // lid sheen
    ctx.drawLinearGradient(grad([c(1, 1, 1, 0.5), c(1, 1, 1, 0)], [0, 1]),
                           start: CGPoint(x: 0, y: 724), end: CGPoint(x: 0, y: 924), options: [])
case "b":
    // Glossy black, notch drawn by light, one flowing waveform line
    ctx.drawLinearGradient(grad([c(0.16, 0.16, 0.18), c(0.02, 0.02, 0.03)], [0, 1]),
                           start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 924), options: ext)
    let notch = notchPath(cx: 512, top: 100, w: 300, h: 110, ear: 26, r: 40)
    ctx.addPath(notch); ctx.setFillColor(c(0, 0, 0)); ctx.fillPath()
    ctx.saveGState()
    ctx.addPath(notch); ctx.setStrokeColor(c(1, 1, 1, 0.18)); ctx.setLineWidth(3); ctx.strokePath()
    ctx.restoreGState()
    // waveform line
    let wave = CGMutablePath()
    for i in 0...300 {
        let u = Double(i) / 300
        let x = 210 + 604 * u
        let env = sin(u * .pi)                                 // fades at both ends
        let y = 560 + (sin(u * 2 * .pi * 3.2) * 0.65 + sin(u * 2 * .pi * 7.1) * 0.35) * 170 * env
        i == 0 ? wave.move(to: CGPoint(x: x, y: y)) : wave.addLine(to: CGPoint(x: x, y: y))
    }
    let stroked = wave.copy(strokingWithWidth: 26, lineCap: .round, lineJoin: .round, miterLimit: 10)
    gradientFill(stroked, rainbow, from: CGPoint(x: 210, y: 0), to: CGPoint(x: 814, y: 0), glow: c(0.7, 0.4, 1, 1), blur: 60)
    gradientFill(stroked, rainbow, from: CGPoint(x: 210, y: 0), to: CGPoint(x: 814, y: 0))
    ctx.drawLinearGradient(grad([c(1, 1, 1, 0.1), c(1, 1, 1, 0)], [0, 1]),
                           start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 500), options: [])
default:
    // Apple Music-style vivid gradient with white glyph
    ctx.drawLinearGradient(grad([c(1, 0.42, 0.5), c(0.98, 0.17, 0.33), c(0.86, 0.08, 0.4)], [0, 0.6, 1]),
                           start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 924), options: ext)
    ctx.drawRadialGradient(grad([c(1, 0.75, 0.6, 0.45), c(1, 0.75, 0.6, 0)], [0, 1]),
                           startCenter: CGPoint(x: 300, y: 160), startRadius: 0, endCenter: CGPoint(x: 300, y: 160), endRadius: 520, options: [])
    let white = c(1, 1, 1)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 10), blur: 24, color: c(0.45, 0, 0.1, 0.35))
    let notch = notchPath(cx: 512, top: 250, w: 380, h: 120, ear: 0, r: 52)
    let notchPill = CGPath(roundedRect: CGRect(x: 322, y: 268, width: 380, height: 120), cornerWidth: 60, cornerHeight: 60, transform: nil)
    _ = notch
    ctx.addPath(notchPill); ctx.setFillColor(white); ctx.fillPath()
    let (b, _, _) = bars([0.4, 0.75, 1.0, 0.6, 0.85, 0.45], cx: 512, cy: 600, w: 44, gap: 30, maxH: 260)
    ctx.addPath(b); ctx.setFillColor(white); ctx.fillPath()
    ctx.restoreGState()
    // tiny camera dot in the island (red tint)
    ctx.addEllipse(in: CGRect(x: 640, y: 312, width: 32, height: 32)); ctx.setFillColor(c(0.98, 0.25, 0.38, 0.9)); ctx.fillPath()
    ctx.drawLinearGradient(grad([c(1, 1, 1, 0.14), c(1, 1, 1, 0)], [0, 1]),
                           start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 520), options: [])
}
ctx.restoreGState()
ctx.saveGState(); ctx.addPath(shape); ctx.clip()
ctx.addPath(shape); ctx.setStrokeColor(c(1, 1, 1, variant == "a" ? 0.5 : 0.14)); ctx.setLineWidth(4); ctx.strokePath()
ctx.restoreGState()

let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
