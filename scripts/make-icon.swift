// Renders the betterNotch app icon (1024×1024 PNG). Usage: swift make-icon.swift out.png
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
// Flip to a top-left origin
ctx.translateBy(x: 0, y: CGFloat(size))
ctx.scaleBy(x: 1, y: -1)

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: cs, components: [r, g, b, a])!
}
let pink = rgb(1.0, 0.24, 0.55), purple = rgb(0.55, 0.36, 1.0), cyan = rgb(0.18, 0.9, 1.0)
let neon = CGGradient(colorsSpace: cs, colors: [pink, purple, cyan] as CFArray, locations: [0, 0.5, 1])!

// Squircle background
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 18), blur: 40, color: rgb(0, 0, 0, 0.45))
ctx.addPath(tilePath); ctx.setFillColor(rgb(0.05, 0.05, 0.08)); ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(tilePath); ctx.clip()
let bg = CGGradient(colorsSpace: cs, colors: [rgb(0.13, 0.11, 0.2), rgb(0.03, 0.03, 0.05)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])
// soft color wash at the bottom
let wash = CGGradient(colorsSpace: cs, colors: [rgb(0.55, 0.36, 1.0, 0.35), rgb(0.55, 0.36, 1.0, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(wash, startCenter: CGPoint(x: 512, y: 980), startRadius: 0,
                       endCenter: CGPoint(x: 512, y: 980), endRadius: 520, options: [])

// Notch hanging from the top edge
func notchPath(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, t: CGFloat, b: CGFloat) -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: x, y: y))
    p.addQuadCurve(to: CGPoint(x: x + t, y: y + t), control: CGPoint(x: x + t, y: y))
    p.addLine(to: CGPoint(x: x + t, y: y + h - b))
    p.addQuadCurve(to: CGPoint(x: x + t + b, y: y + h), control: CGPoint(x: x + t, y: y + h))
    p.addLine(to: CGPoint(x: x + w - t - b, y: y + h))
    p.addQuadCurve(to: CGPoint(x: x + w - t, y: y + h - b), control: CGPoint(x: x + w - t, y: y + h))
    p.addLine(to: CGPoint(x: x + w - t, y: y + t))
    p.addQuadCurve(to: CGPoint(x: x + w, y: y), control: CGPoint(x: x + w - t, y: y))
    p.closeSubpath()
    return p
}
let notch = notchPath(x: 232, y: 100, w: 560, h: 190, t: 30, b: 70)

func strokeNeon(_ path: CGPath, width: CGFloat, blur: CGFloat, glow: CGColor, alpha: CGFloat) {
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: blur, color: glow)
    ctx.setAlpha(alpha)
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.addPath(path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10))
    ctx.clip()
    ctx.drawLinearGradient(neon, start: CGPoint(x: 232, y: 0), end: CGPoint(x: 792, y: 0), options: [])
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}
strokeNeon(notch, width: 40, blur: 90, glow: rgb(0.7, 0.3, 1, 1), alpha: 0.55)
strokeNeon(notch, width: 16, blur: 30, glow: rgb(1, 0.3, 0.7, 1), alpha: 0.9)
ctx.addPath(notch); ctx.setFillColor(rgb(0, 0, 0)); ctx.fillPath()
strokeNeon(notch, width: 5, blur: 6, glow: rgb(1, 1, 1, 0.6), alpha: 1)

// Spectrum bars
let heights: [CGFloat] = [0.35, 0.6, 0.9, 0.7, 1.0, 0.75, 0.95, 0.55, 0.3]
let barW: CGFloat = 46, gap: CGFloat = 26
let totalW = CGFloat(heights.count) * barW + CGFloat(heights.count - 1) * gap
let startX = 512 - totalW / 2, midY: CGFloat = 610, maxH: CGFloat = 330
let bars = CGMutablePath()
for (i, h) in heights.enumerated() {
    let bh = max(barW, h * maxH)
    bars.addPath(CGPath(roundedRect: CGRect(x: startX + CGFloat(i) * (barW + gap), y: midY - bh / 2, width: barW, height: bh),
                        cornerWidth: barW / 2, cornerHeight: barW / 2, transform: nil))
}
for (blur, alpha) in [(70.0, 0.6), (0.0, 1.0)] as [(CGFloat, CGFloat)] {
    ctx.saveGState()
    if blur > 0 { ctx.setShadow(offset: .zero, blur: blur, color: rgb(0.6, 0.35, 1, 1)) }
    ctx.setAlpha(alpha)
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.addPath(bars); ctx.clip()
    ctx.drawLinearGradient(neon, start: CGPoint(x: startX, y: 0), end: CGPoint(x: startX + totalW, y: 0), options: [])
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}
ctx.restoreGState()

// Subtle rim
ctx.addPath(tilePath); ctx.setStrokeColor(rgb(1, 1, 1, 0.1)); ctx.setLineWidth(3); ctx.strokePath()

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
