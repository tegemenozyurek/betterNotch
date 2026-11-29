// Renders the betterNotch app icon (1024×1024 PNG) in the macOS icon style.
// Usage: swift make-icon.swift out.png
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let cs = CGColorSpace(name: CGColorSpace.displayP3)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.translateBy(x: 0, y: CGFloat(size))
ctx.scaleBy(x: 1, y: -1)   // top-left origin

func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: cs, components: [r, g, b, a])!
}
func gradient(_ colors: [CGColor], _ locs: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locs)!
}

/// Apple's continuous-corner icon shape (superellipse, n ≈ 5) on the macOS 1024 grid (824 pt tile).
func squircle(_ r: CGRect) -> CGPath {
    let p = CGMutablePath()
    let n = 5.0, a = Double(r.width / 2), b = Double(r.height / 2)
    let cx = Double(r.midX), cy = Double(r.midY)
    for i in 0...720 {
        let t = Double(i) / 720 * 2 * .pi
        let ct = cos(t), st = sin(t)
        let x = cx + a * (ct < 0 ? -1 : 1) * pow(abs(ct), 2 / n)
        let y = cy + b * (st < 0 ? -1 : 1) * pow(abs(st), 2 / n)
        i == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
    }
    p.closeSubpath()
    return p
}

let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let shape = squircle(tile)

// Drop shadow (macOS icon grid style)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 12), blur: 28, color: c(0, 0, 0, 0.42))
ctx.addPath(shape); ctx.setFillColor(c(0.05, 0.05, 0.1)); ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(shape); ctx.clip()

// Background: deep indigo → midnight, with a soft violet light from the top-left
ctx.drawLinearGradient(gradient([c(0.27, 0.22, 0.62), c(0.13, 0.1, 0.33), c(0.04, 0.04, 0.12)], [0, 0.55, 1]),
                       start: CGPoint(x: 300, y: 100), end: CGPoint(x: 724, y: 924),
                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
ctx.drawRadialGradient(gradient([c(0.62, 0.45, 1, 0.55), c(0.62, 0.45, 1, 0)], [0, 1]),
                       startCenter: CGPoint(x: 260, y: 170), startRadius: 0,
                       endCenter: CGPoint(x: 260, y: 170), endRadius: 560, options: [])

// Neon light spilling below the island (pink → violet → cyan)
let glowY: CGFloat = 610
for (x, col, rad) in [(390.0, c(1, 0.3, 0.62, 0.75), 250.0), (512.0, c(0.6, 0.4, 1, 0.7), 270.0), (640.0, c(0.2, 0.85, 1, 0.7), 250.0)]
    as [(CGFloat, CGColor, CGFloat)] {
    ctx.drawRadialGradient(gradient([col, col.copy(alpha: 0)!], [0, 1]),
                           startCenter: CGPoint(x: x, y: glowY), startRadius: 0,
                           endCenter: CGPoint(x: x, y: glowY), endRadius: rad, options: [])
}

// The island: glossy black capsule
let island = CGRect(x: 232, y: 392, width: 560, height: 176)
let islandPath = CGPath(roundedRect: island, cornerWidth: 88, cornerHeight: 88, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 22), blur: 46, color: c(0, 0, 0, 0.6))
ctx.addPath(islandPath); ctx.setFillColor(c(0, 0, 0)); ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(islandPath); ctx.clip()
ctx.drawLinearGradient(gradient([c(0.17, 0.17, 0.2), c(0.02, 0.02, 0.03), c(0, 0, 0)], [0, 0.45, 1]),
                       start: CGPoint(x: 0, y: island.minY), end: CGPoint(x: 0, y: island.maxY), options: [])
ctx.restoreGState()
// rim light along the top edge
ctx.saveGState()
ctx.addPath(islandPath)
ctx.replacePathWithStrokedPath()
ctx.clip()
ctx.drawLinearGradient(gradient([c(1, 1, 1, 0.38), c(1, 1, 1, 0.04), c(1, 1, 1, 0)], [0, 0.4, 1]),
                       start: CGPoint(x: 0, y: island.minY), end: CGPoint(x: 0, y: island.maxY), options: [])
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(islandPath); ctx.setStrokeColor(c(1, 1, 1, 0.12)); ctx.setLineWidth(3); ctx.strokePath()
ctx.restoreGState()

// Album art orb (left)
let orb = CGRect(x: island.minX + 34, y: island.midY - 54, width: 108, height: 108)
ctx.saveGState()
ctx.addEllipse(in: orb); ctx.clip()
ctx.drawLinearGradient(gradient([c(1, 0.62, 0.3), c(1, 0.3, 0.55), c(0.55, 0.3, 0.95)], [0, 0.55, 1]),
                       start: CGPoint(x: orb.minX, y: orb.minY), end: CGPoint(x: orb.maxX, y: orb.maxY), options: [])
ctx.drawRadialGradient(gradient([c(1, 1, 1, 0.55), c(1, 1, 1, 0)], [0, 1]),
                       startCenter: CGPoint(x: orb.minX + 34, y: orb.minY + 28), startRadius: 0,
                       endCenter: CGPoint(x: orb.minX + 34, y: orb.minY + 28), endRadius: 70, options: [])
ctx.restoreGState()

// Waveform (right): rounded bars with an iridescent gradient and glow
let heights: [CGFloat] = [0.42, 0.78, 1.0, 0.62, 0.86, 0.5]
let barW: CGFloat = 22, gap: CGFloat = 16, maxH: CGFloat = 112
let totalW = CGFloat(heights.count) * barW + CGFloat(heights.count - 1) * gap
let startX = island.maxX - 56 - totalW
let bars = CGMutablePath()
for (i, h) in heights.enumerated() {
    let bh = max(barW, h * maxH)
    bars.addPath(CGPath(roundedRect: CGRect(x: startX + CGFloat(i) * (barW + gap), y: island.midY - bh / 2, width: barW, height: bh),
                        cornerWidth: barW / 2, cornerHeight: barW / 2, transform: nil))
}
let iridescent = gradient([c(1, 0.35, 0.65), c(0.66, 0.42, 1), c(0.28, 0.85, 1)], [0, 0.5, 1])
for (blur, alpha) in [(26.0, 0.9), (0.0, 1.0)] as [(CGFloat, CGFloat)] {
    ctx.saveGState()
    if blur > 0 { ctx.setShadow(offset: .zero, blur: blur, color: c(0.6, 0.45, 1, 1)) }
    ctx.setAlpha(alpha)
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.addPath(bars); ctx.clip()
    ctx.drawLinearGradient(iridescent, start: CGPoint(x: startX, y: 0), end: CGPoint(x: startX + totalW, y: 0), options: [])
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}

// Glass sheen over the top of the tile
ctx.drawLinearGradient(gradient([c(1, 1, 1, 0.16), c(1, 1, 1, 0.03), c(1, 1, 1, 0)], [0, 0.42, 0.6]),
                       start: CGPoint(x: 0, y: tile.minY), end: CGPoint(x: 0, y: tile.maxY), options: [])
ctx.restoreGState()

// Hairline inner edge
ctx.saveGState()
ctx.addPath(shape); ctx.clip()
ctx.addPath(shape); ctx.setStrokeColor(c(1, 1, 1, 0.14)); ctx.setLineWidth(4); ctx.strokePath()
ctx.restoreGState()

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
