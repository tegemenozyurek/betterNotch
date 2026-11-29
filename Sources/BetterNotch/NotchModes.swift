import SwiftUI

/// What the notch is showing right now.
enum NotchMode: Equatable {
    case idle, music, audio, meeting
}

/// Shared services, so Settings (preview, tap test) can reach the live app state.
final class AppServices {
    static let shared = AppServices()
    let analyzer = SpectrumAnalyzer()
    lazy var driver = SpectrumDriver(analyzer: analyzer)
    let player = NowPlayingModel()
    let meeting = MeetingDetector()
    let taps = TapDetector()
    let state = NotchState()
}

extension Accent {
    static let meeting = Accent(
        primary: Color(red: 0.25, green: 0.92, blue: 0.55),
        palette: [Color(red: 0.25, green: 0.92, blue: 0.55), Color(red: 0.2, green: 0.85, blue: 0.85),
                  Color(red: 0.55, green: 1.0, blue: 0.6)],
        rainbow: false)
}

// MARK: - Electric style

/// The notch's edge itself is electrified: jittering plasma strands hug the outline,
/// two bright currents race along it, and sparks fly off on the beat.
struct ElectricOutline: View {
    @ObservedObject var driver: SpectrumDriver
    let palette: [Color]
    let intensity: Double
    let bodyWidth: CGFloat
    let height: CGFloat
    let radius: CGFloat
    let active: Bool
    let useLevel: Bool
    @StateObject private var sparks = SparkSystem()

    static let margin: CGFloat = 70

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !active)) { tl in
            Canvas { ctx, size in
                guard active else { return }
                let t = tl.date.timeIntervalSinceReferenceDate
                let raw = useLevel ? min(1, Double(driver.level) * 1.6) : Double(driver.bass)
                let energy = min(1.4, (0.25 + 0.75 * raw) * intensity)
                let left = (size.width - bodyWidth) / 2
                let pts = Self.outline(left: left, right: left + bodyWidth, height: height, radius: radius)
                guard pts.count > 4 else { return }
                let normals = Self.normals(pts)
                let main = palette.first ?? .cyan
                let second = palette.count > 1 ? palette[1] : main

                // The spectrum is spread along the outline: bass on the left side, mids along
                // the bottom, treble up the right side. Each stretch of edge dances to its band.
                let bands = driver.resampled(48)
                let n = pts.count
                let reach: [Double] = (0..<n).map { i in
                    let u = Double(i) / Double(max(n - 1, 1)) * Double(bands.count - 1)
                    let lo = Int(u), hi = min(lo + 1, bands.count - 1), f = u - Double(lo)
                    let v = Double(bands[lo]) * (1 - f) + Double(bands[hi]) * f
                    return v
                }
                let bass = Double(driver.bass)
                let crackle = Int(t * (14 + 40 * energy))          // faster crackle when it's loud

                // a wide flash on every kick
                if bass > 0.35 {
                    var edge = Path()
                    edge.addLines(pts)
                    ctx.drawLayer { l in
                        l.addFilter(.blur(radius: 10 + 10 * bass))
                        l.stroke(edge, with: .color(main.opacity(min(0.9, (bass - 0.35) * 1.6 * intensity))), lineWidth: 8)
                    }
                }

                for strand in 0..<3 {
                    var rng = SeededRandom(seed: UInt64(truncatingIfNeeded: crackle * 31 + strand * 977))
                    let fs = Double(strand)
                    let weight = strand == 0 ? 1.0 : 0.65
                    var path = Path()
                    for i in pts.indices {
                        let fi = Double(i)
                        let a1: Double = fi * 0.31 + t * (6 + fs * 3 + 10 * energy) + fs * 2.1
                        let a2: Double = fi * 0.87 - t * (9 + 12 * energy)
                        let wave: Double = sin(a1) * 0.5 + sin(a2) * 0.25
                        let jitter: Double = rng.range(-0.45, 0.45)
                        let amp: Double = (0.7 + 10 * pow(reach[i], 0.85) * intensity + 2.5 * bass) * weight
                        let d: Double = amp * (0.35 + wave + jitter)
                        let p = CGPoint(x: pts[i].x + normals[i].dx * d, y: pts[i].y + normals[i].dy * d)
                        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    }
                    let color = strand == 1 ? second : main
                    ctx.drawLayer { l in
                        l.addFilter(.blur(radius: 3 + 5 * energy))
                        l.stroke(path, with: .color(color.opacity(0.45 + 0.4 * min(1, energy))), lineWidth: 3 + 2 * energy)
                    }
                    ctx.stroke(path, with: .color(color.opacity(0.95)),
                               style: StrokeStyle(lineWidth: strand == 0 ? 1.3 + 0.8 * energy : 0.9,
                                                  lineCap: .round, lineJoin: .round))
                }

                // Sparks fly off the loudest stretch of edge on the beat
                if let peak = reach.indices.max(by: { reach[$0] < reach[$1] }) {
                    sparks.emitIfBeat(at: pts[peak], normal: normals[peak], energy: energy, time: t,
                                      color: peak < n / 2 ? main : second)
                }
                sparks.update(time: t)
                for s in sparks.particles {
                    let a = max(0, s.life)
                    let tail = CGPoint(x: s.p.x - s.v.dx * 0.03, y: s.p.y - s.v.dy * 0.03)
                    var line = Path()
                    line.move(to: tail)
                    line.addLine(to: s.p)
                    ctx.drawLayer { l in
                        l.addFilter(.blur(radius: 2))
                        l.stroke(line, with: .color(s.color.opacity(a)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    }
                    ctx.stroke(line, with: .color(s.color.opacity(a)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// Points along the notch's sides and bottom (not the top edge).
    static func outline(left: CGFloat, right: CGFloat, height h: CGFloat, radius r0: CGFloat) -> [CGPoint] {
        let step: CGFloat = 3
        let r = min(r0, h / 2)
        var pts: [CGPoint] = []
        var y: CGFloat = 2
        while y < h - r { pts.append(CGPoint(x: left, y: y)); y += step }
        let arcN = max(3, Int((.pi / 2 * r) / step))
        for i in 0...arcN {
            let a = Double.pi - Double(i) / Double(arcN) * .pi / 2
            pts.append(CGPoint(x: left + r + r * cos(a), y: h - r + r * sin(a)))
        }
        var x = left + r + step
        while x < right - r { pts.append(CGPoint(x: x, y: h)); x += step }
        for i in 0...arcN {
            let a = Double.pi / 2 - Double(i) / Double(arcN) * .pi / 2
            pts.append(CGPoint(x: right - r + r * cos(a), y: h - r + r * sin(a)))
        }
        y = h - r - step
        while y > 2 { pts.append(CGPoint(x: right, y: y)); y -= step }
        return pts
    }

    /// Outward normals.
    static func normals(_ p: [CGPoint]) -> [CGVector] {
        p.indices.map { i in
            let a = p[max(i - 1, 0)], b = p[min(i + 1, p.count - 1)]
            let tx = b.x - a.x, ty = b.y - a.y
            let len = max(0.0001, (tx * tx + ty * ty).squareRoot())
            return CGVector(dx: -ty / len, dy: tx / len)
        }
    }
}

final class SparkSystem: ObservableObject {
    struct Spark { var p: CGPoint; var v: CGVector; var life: Double; let color: Color }
    private(set) var particles: [Spark] = []
    private var lastTime: Double = 0
    private var lastEmit: Double = 0
    private var lastEnergy: Double = 0

    func emitIfBeat(at p: CGPoint, normal n: CGVector, energy: Double, time t: Double, color: Color) {
        defer { lastEnergy = energy }
        guard energy > 0.6, energy - lastEnergy > 0.03 || t - lastEmit > 0.5, t - lastEmit > 0.1 else { return }
        lastEmit = t
        var rng = SeededRandom(seed: UInt64(truncatingIfNeeded: Int(t * 1000)))
        for _ in 0..<Int(3 + 5 * min(1, energy)) {
            let spread = rng.range(-0.9, 0.9)
            let speed = rng.range(60, 160) * energy
            let dx = n.dx * cos(spread) - n.dy * sin(spread)
            let dy = n.dx * sin(spread) + n.dy * cos(spread)
            particles.append(Spark(p: p, v: CGVector(dx: dx * speed, dy: dy * speed), life: 1, color: color))
        }
        if particles.count > 120 { particles.removeFirst(particles.count - 120) }
    }

    func update(time t: Double) {
        let dt = min(0.05, max(0, t - lastTime))
        lastTime = t
        for i in particles.indices {
            particles[i].p.x += particles[i].v.dx * dt
            particles[i].p.y += particles[i].v.dy * dt
            particles[i].v.dy += 260 * dt          // gravity
            particles[i].v.dx *= 0.97
            particles[i].life -= dt * 2.4
        }
        particles.removeAll { $0.life <= 0 }
    }
}

// MARK: - Electric Leak style

/// Electricity leaking around the notch like a faulty wire: jagged, branching arcs strike
/// between points on the edge, flicker in and out at random, and discharge hard on the beat.
struct ElectricLeak: View {
    @ObservedObject var driver: SpectrumDriver
    let intensity: Double
    let bodyWidth: CGFloat
    let height: CGFloat
    let radius: CGFloat
    let active: Bool
    let useLevel: Bool
    @StateObject private var sparks = SparkSystem()
    @StateObject private var beat = BeatTracker()

    static let blue = Color(red: 0.3, green: 0.6, blue: 1.0)
    static let ice = Color(red: 0.7, green: 0.88, blue: 1.0)
    static let violet = Color(red: 0.55, green: 0.5, blue: 1.0)

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !active)) { tl in
            Canvas { ctx, size in
                guard active else { return }
                let t = tl.date.timeIntervalSinceReferenceDate
                let raw = useLevel ? min(1, Double(driver.level) * 1.6) : Double(driver.bass)
                let energy = min(1.5, (0.15 + 0.85 * raw) * intensity)
                let left = (size.width - bodyWidth) / 2
                let pts = ElectricOutline.outline(left: left, right: left + bodyWidth, height: height, radius: radius)
                let n = pts.count
                guard n > 8 else { return }
                let normals = ElectricOutline.normals(pts)
                let kick = beat.update(raw, time: t)

                // Strikes are re-rolled ~22-40 times a second: they jump, they don't glide.
                let slot = Int(t * (22 + 18 * energy))
                var rng = SeededRandom(seed: UInt64(truncatingIfNeeded: slot &* 7919 &+ 17))
                // faulty-wire flicker: some slots are dim or completely dark
                let flicker = rng.next()
                let dark = flicker < 0.18 - 0.12 * min(1, energy) && kick < 0.2
                let level = dark ? 0.0 : (0.55 + 0.45 * rng.next()) * (0.6 + 0.4 * min(1, energy))

                var bolts: [(Path, Double)] = []          // path, strength

                if level > 0 {
                    // 1) arcs crawling along the edge, between two points of the outline
                    let count = 1 + Int((3.5 * energy).rounded())
                    for _ in 0..<count {
                        guard rng.next() < 0.45 + 0.5 * min(1, energy) else { continue }
                        let a = Int(rng.range(0, Double(n - 1)))
                        let span = Int(rng.range(6, 14 + 30 * energy))
                        let b = min(n - 1, max(0, a + (rng.next() < 0.5 ? span : -span)))
                        guard abs(b - a) > 3 else { continue }
                        // lift the endpoints slightly off the edge so the arc hugs the outside
                        let pa = Self.offset(pts[a], normals[a], rng.range(0.5, 2.5))
                        let pb = Self.offset(pts[b], normals[b], rng.range(0.5, 2.5))
                        let mid = (a + b) / 2
                        let bulge = rng.range(2, 6 + 6 * energy)
                        let path = Self.lightning(from: pa, to: pb, via: Self.offset(pts[mid], normals[mid], bulge),
                                                  roughness: 0.32, depth: 5, rng: &rng, branches: energy > 0.5 ? 2 : 1)
                        bolts.append((path, level * rng.range(0.6, 1)))
                    }
                    // 2) short arcs jumping out into the air
                    if rng.next() < 0.2 + 0.5 * min(1, energy) {
                        let a = Int(rng.range(0, Double(n - 1)))
                        let len = rng.range(8, 16 + 22 * energy)
                        let side = CGVector(dx: normals[a].dx + rng.range(-0.5, 0.5), dy: normals[a].dy + rng.range(-0.2, 0.6))
                        let end = CGPoint(x: pts[a].x + side.dx * len, y: pts[a].y + side.dy * len)
                        let path = Self.lightning(from: pts[a], to: end, via: nil, roughness: 0.4, depth: 4, rng: &rng, branches: 1)
                        bolts.append((path, level * 0.8))
                    }
                }
                // 3) on a hard kick: one big discharge across the bottom, corner to corner
                if kick > 0.35 {
                    var krng = SeededRandom(seed: UInt64(truncatingIfNeeded: Int(t * 30) &* 31))
                    let a = Int(Double(n) * krng.range(0.08, 0.3))
                    let b = Int(Double(n) * krng.range(0.7, 0.92))
                    let mid = (a + b) / 2
                    let path = Self.lightning(from: pts[a], to: pts[b],
                                              via: Self.offset(pts[mid], normals[mid], krng.range(6, 14)),
                                              roughness: 0.28, depth: 6, rng: &krng, branches: 3)
                    bolts.append((path, min(1.3, 0.7 + kick)))
                    let c = Int(krng.range(Double(a), Double(b)))
                    sparks.emitIfBeat(at: pts[c], normal: normals[c], energy: max(energy, 0.8), time: t, color: Self.ice)
                }

                // bloom behind everything on a kick
                if kick > 0.2 {
                    var edge = Path()
                    edge.addLines(pts)
                    ctx.drawLayer { l in
                        l.addFilter(.blur(radius: 14))
                        l.stroke(edge, with: .color(Self.blue.opacity(min(0.7, kick * 0.9))), lineWidth: 10)
                    }
                }

                // draw the arcs: wide blue glow, violet-blue halo, thin white-hot core
                for (path, strength) in bolts {
                    ctx.drawLayer { l in
                        l.addFilter(.blur(radius: 7))
                        l.stroke(path, with: .color(Self.blue.opacity(0.75 * strength)), lineWidth: 5)
                    }
                    ctx.drawLayer { l in
                        l.addFilter(.blur(radius: 2))
                        l.stroke(path, with: .color(Self.violet.opacity(0.8 * strength)), lineWidth: 2.4)
                    }
                    ctx.stroke(path, with: .color(Self.ice.opacity(min(1, strength))),
                               style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .miter))
                    ctx.stroke(path, with: .color(.white.opacity(min(1, strength))),
                               style: StrokeStyle(lineWidth: 0.6, lineCap: .round, lineJoin: .miter))
                }

                // sparks
                sparks.update(time: t)
                for sp in sparks.particles {
                    let a = max(0, sp.life)
                    var line = Path()
                    line.move(to: CGPoint(x: sp.p.x - sp.v.dx * 0.025, y: sp.p.y - sp.v.dy * 0.025))
                    line.addLine(to: sp.p)
                    ctx.drawLayer { l in
                        l.addFilter(.blur(radius: 2))
                        l.stroke(line, with: .color(Self.blue.opacity(a)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                    }
                    ctx.stroke(line, with: .color(Self.ice.opacity(a)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
                }

                // Keep the notch itself pitch black: light spilling inside would make the real
                // (unlit) camera notch stand out. Arcs that dip inside now pass "behind" it.
                let body = Path(roundedRect: CGRect(x: left + 1, y: -20, width: bodyWidth - 2, height: height + 19),
                                cornerRadius: max(0, radius - 1))
                ctx.fill(body, with: .color(.black))
            }
        }
        .allowsHitTesting(false)
    }

    static func offset(_ p: CGPoint, _ n: CGVector, _ d: Double) -> CGPoint {
        CGPoint(x: p.x + n.dx * d, y: p.y + n.dy * d)
    }

    /// A jagged lightning path (midpoint displacement), optionally bent through `via`, with branches.
    static func lightning(from a: CGPoint, to b: CGPoint, via: CGPoint?, roughness: Double, depth: Int,
                          rng: inout SeededRandom, branches: Int) -> Path {
        var points = [a, via ?? CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), b]
        for _ in 0..<depth {
            var next: [CGPoint] = [points[0]]
            for k in 0..<(points.count - 1) {
                let p = points[k], q = points[k + 1]
                let dx = q.x - p.x, dy = q.y - p.y
                let len = (dx * dx + dy * dy).squareRoot()
                let off = rng.range(-1, 1) * len * roughness
                let m = CGPoint(x: (p.x + q.x) / 2 - dy / max(len, 0.001) * off,
                                y: (p.y + q.y) / 2 + dx / max(len, 0.001) * off)
                next.append(m)
                next.append(q)
            }
            points = next
        }
        var path = Path()
        path.addLines(points)
        // forks: short jagged offshoots from random points along the bolt
        for _ in 0..<branches where points.count > 6 {
            guard rng.next() < 0.7 else { continue }
            let i = Int(rng.range(2, Double(points.count - 3)))
            let p = points[i], q = points[min(i + 2, points.count - 1)]
            let dx = q.x - p.x, dy = q.y - p.y
            let len = max(0.001, (dx * dx + dy * dy).squareRoot())
            let reach = rng.range(6, 14)
            let turn = rng.next() < 0.5 ? 1.0 : -1.0
            let end = CGPoint(x: p.x + (dx / len * 0.6 - dy / len * 0.8 * turn) * reach,
                              y: p.y + (dy / len * 0.6 + dx / len * 0.8 * turn) * reach)
            var sub = [p, end]
            for _ in 0..<3 {
                var nx: [CGPoint] = [sub[0]]
                for k in 0..<(sub.count - 1) {
                    let u = sub[k], v = sub[k + 1]
                    let ex = v.x - u.x, ey = v.y - u.y
                    let l = max(0.001, (ex * ex + ey * ey).squareRoot())
                    let off = rng.range(-1, 1) * l * 0.35
                    nx.append(CGPoint(x: (u.x + v.x) / 2 - ey / l * off, y: (u.y + v.y) / 2 + ex / l * off))
                    nx.append(v)
                }
                sub = nx
            }
            path.addLines(sub)
        }
        return path
    }
}

/// Turns the smoothed bass into short "kick" pulses (onset detection with a quick decay).
final class BeatTracker: ObservableObject {
    private var average: Double = 0
    private var pulse: Double = 0
    private var last: Double = 0

    func update(_ value: Double, time t: Double) -> Double {
        let dt = last == 0 ? 0 : min(0.05, max(0, t - last))
        last = t
        if value - average > 0.06 && value > 0.3 { pulse = min(1, pulse + (value - average) * 4) }
        average += (value - average) * min(1, dt * 6)
        pulse = max(0, pulse - dt * 4)
        return pulse
    }
}

/// Integrates a speed over time into a phase, without triggering SwiftUI updates.
final class PhaseClock: ObservableObject {
    private(set) var phase: Double = 0
    private var last: Double = 0

    func advance(to t: Double, speed: Double) -> Double {
        let dt = last == 0 ? 0 : min(0.05, max(0, t - last))
        last = t
        phase += dt * speed
        return phase
    }
}

// MARK: - Smoke style

/// Soft, tinted smoke curls out from under the notch and swells with the music.
struct SmokeView: View {
    @ObservedObject var driver: SpectrumDriver
    let palette: [Color]
    let intensity: Double
    let bodyWidth: CGFloat
    let height: CGFloat
    let active: Bool
    let useLevel: Bool
    @StateObject private var smoke = SmokeSystem()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !active && smoke.isEmpty)) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate
                let raw = useLevel ? min(1, Double(driver.level) * 1.6) : Double(driver.bass)
                let energy = active ? min(1.5, (0.2 + 0.8 * raw) * intensity) : 0
                let left = (size.width - bodyWidth) / 2
                smoke.step(time: t, energy: energy, left: left, right: left + bodyWidth, bottom: height,
                           colors: palette.isEmpty ? [.white] : palette)

                // the whole plume breathes with the music
                let breath = 0.45 + 0.55 * min(1, energy)
                ctx.drawLayer { l in
                    l.addFilter(.blur(radius: 9))
                    for p in smoke.puffs {
                        let r = p.radius
                        l.fill(Path(ellipseIn: CGRect(x: p.pos.x - r, y: p.pos.y - r * 0.75, width: 2 * r, height: 1.5 * r)),
                               with: .color(p.color.opacity(p.alpha * 0.55 * breath)))
                    }
                }
                // thin wisps stretched along the drift direction
                ctx.drawLayer { l in
                    l.addFilter(.blur(radius: 2.5))
                    for p in smoke.puffs where p.age > 0.15 {
                        let len = max(1, (p.vel.dx * p.vel.dx + p.vel.dy * p.vel.dy).squareRoot())
                        let ux = p.vel.dx / len, uy = p.vel.dy / len
                        var w = Path()
                        w.move(to: CGPoint(x: p.pos.x - ux * p.radius * 0.9, y: p.pos.y - uy * p.radius * 0.9))
                        w.addQuadCurve(to: CGPoint(x: p.pos.x + ux * p.radius * 0.9, y: p.pos.y + uy * p.radius * 0.9),
                                       control: CGPoint(x: p.pos.x - uy * p.radius * 0.5, y: p.pos.y + ux * p.radius * 0.5))
                        l.stroke(w, with: .color(p.color.opacity(p.alpha * 0.3 * breath)), lineWidth: 1.6)
                    }
                }
                // the notch sits on top, so the smoke seems to pour out from underneath it
                let body = Path(roundedRect: CGRect(x: left, y: -20, width: bodyWidth, height: height + 20), cornerRadius: 12)
                ctx.fill(body, with: .color(.black))
            }
        }
        .allowsHitTesting(false)
    }
}

final class SmokeSystem: ObservableObject {
    struct Puff {
        var pos: CGPoint
        var vel: CGVector
        var radius: Double
        var growth: Double
        var age: Double
        let life: Double
        let color: Color
        let seed: Double
        var alpha: Double {
            let x = age / life
            return x < 0.15 ? x / 0.15 : max(0, 1 - (x - 0.15) / 0.85)
        }
    }

    private(set) var puffs: [Puff] = []
    private var lastTime: Double = 0
    private var carry: Double = 0
    private var counter = 0
    private var previousEnergy: Double = 0
    private var lastBurst: Double = 0
    var isEmpty: Bool { puffs.isEmpty }

    func step(time t: Double, energy: Double, left: CGFloat, right: CGFloat, bottom: CGFloat, colors: [Color]) {
        let dt = lastTime == 0 ? 0 : min(0.05, max(0, t - lastTime))
        lastTime = t

        // Emit: a thin trickle between beats, a puff of smoke on every kick
        var toEmit = 0
        carry += dt * (3 + 16 * energy)
        while carry >= 1 { carry -= 1; toEmit += 1 }
        let onset = energy - previousEnergy
        if energy > 0.4, onset > 0.035, t - lastBurst > 0.12 {
            lastBurst = t
            toEmit += Int(8 + 12 * min(1, energy))
        }
        previousEnergy = previousEnergy * 0.6 + energy * 0.4
        let kick = t - lastBurst < 0.08 ? 1.6 : 1.0            // burst puffs shoot out faster
        for _ in 0..<(energy > 0 ? toEmit : 0) {
            counter += 1
            var rng = SeededRandom(seed: UInt64(truncatingIfNeeded: counter &* 2654435761))
            let fromSide = rng.next() < 0.35
            let x: Double, y: Double, vx: Double, vy: Double
            if fromSide {
                let side: Double = rng.next() < 0.5 ? -1 : 1
                x = side < 0 ? Double(left) + 2 : Double(right) - 2
                y = rng.range(Double(bottom) * 0.35, Double(bottom) - 4)
                vx = side * rng.range(16, 34) * (0.5 + energy) * kick
                vy = rng.range(-2, 8)
            } else {
                x = rng.range(Double(left) + 14, Double(right) - 14)
                y = Double(bottom) - 3
                vx = rng.range(-10, 10)
                vy = rng.range(9, 24) * (0.5 + energy) * kick
            }
            // smoke is tinted, not neon: mix the accent with white
            let color = colors[counter % colors.count].blended(withWhite: 0.35)
            puffs.append(Puff(pos: CGPoint(x: x, y: y), vel: CGVector(dx: vx, dy: vy),
                              radius: rng.range(3.5, 6), growth: rng.range(9, 15) * (0.8 + 0.4 * energy),
                              age: 0, life: rng.range(1.1, 1.9), color: color, seed: rng.range(0, 100)))
        }

        // Move: drift + curling turbulence, slow down, grow and fade
        for i in puffs.indices {
            var p = puffs[i]
            let curlX = sin(p.pos.y * 0.08 + t * 1.6 + p.seed) * 12
            let curlY = cos(p.pos.x * 0.07 + t * 1.3 + p.seed) * 7
            p.vel.dx = p.vel.dx * (1 - 2.0 * dt) + curlX * dt
            p.vel.dy = p.vel.dy * (1 - 1.8 * dt) + curlY * dt - 6 * dt      // smoke rises a little
            p.pos.x += p.vel.dx * dt
            p.pos.y += p.vel.dy * dt
            p.radius += p.growth * dt
            p.age += dt
            puffs[i] = p
        }
        puffs.removeAll { $0.age >= $0.life }
        if puffs.count > 320 { puffs.removeFirst(puffs.count - 320) }
    }
}

// MARK: - Liquid style

/// Black liquid drips out of the notch with the bass and gets pulled back in (metaballs),
/// with a soft glow in the artwork's colors underneath.
struct LiquidDrops: View {
    @ObservedObject var driver: SpectrumDriver
    let palette: [Color]
    let intensity: Double
    let bodyWidth: CGFloat
    let height: CGFloat
    let active: Bool
    let useLevel: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !active)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            let raw = useLevel ? min(1, Double(driver.level) * 1.6) : Double(driver.bass)
            let e = active ? min(1.3, (0.15 + 0.85 * raw) * intensity) : 0
            ZStack {
                // colored glow under the goo
                Canvas { ctx, size in
                    let colors = palette + [palette.first ?? .white]
                    let shading = GraphicsContext.Shading.linearGradient(
                        Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0))
                    for blob in Self.blobs(size: size, bodyWidth: bodyWidth, height: height, t: t, e: e) {
                        ctx.fill(blob, with: shading)
                    }
                }
                .blur(radius: 10)
                .opacity(0.45 + 0.5 * min(1, e))

                // the goo itself (blur + alpha threshold = liquid merging)
                Canvas { ctx, size in
                    ctx.addFilter(.alphaThreshold(min: 0.5, color: .black))
                    ctx.addFilter(.blur(radius: 3.2))
                    ctx.drawLayer { l in
                        for blob in Self.blobs(size: size, bodyWidth: bodyWidth, height: height, t: t, e: e) {
                            l.fill(blob, with: .color(.black))
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }

    static func blobs(size: CGSize, bodyWidth: CGFloat, height h: CGFloat, t: Double, e: Double) -> [Path] {
        let left = (size.width - bodyWidth) / 2
        var out = [Path(roundedRect: CGRect(x: left, y: -30, width: bodyWidth, height: h + 30), cornerRadius: 12)]
        // drips from the bottom edge
        let n = 6
        for k in 0..<n {
            let fk = Double(k)
            let period = 1.25 + 0.29 * fk.truncatingRemainder(dividingBy: 4)
            let cycle = (t / period + fk * 0.37).truncatingRemainder(dividingBy: 1)
            // slow ooze down, quick snap back up
            let drip: Double = cycle < 0.75 ? pow(cycle / 0.75, 1.6) : pow(1 - (cycle - 0.75) / 0.25, 2)
            let reach: Double = 0.6 + 0.4 * sin(fk * 2.3)
            let depth: Double = (10 + 40 * e) * drip * reach
            let x = left + bodyWidth * (0.14 + 0.72 * fk / Double(n - 1)) + sin(t * 0.8 + fk) * 6
            let r: Double = 5.5 + 4 * e * (1 - 0.3 * drip)
            let stretch: Double = 1 + 0.5 * drip          // drops elongate as they fall
            out.append(Path(ellipseIn: CGRect(x: x - r, y: h - 2 + depth - r * stretch, width: 2 * r, height: 2 * r * stretch)))
        }
        // liquid swelling out of both sides
        for side in [-1.0, 1.0] {
            let swell = (3 + 15 * e) * (0.5 + 0.5 * sin(t * 2.2 + side))
            let x = side < 0 ? left - swell : left + bodyWidth + swell
            let r = 4.5 + 2.5 * e
            out.append(Path(ellipseIn: CGRect(x: x - r, y: h * 0.55 - r, width: 2 * r, height: 2 * r)))
        }
        return out
    }
}

struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> Double {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return Double(state % 1_000_000) / 1_000_000
    }
    mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
}

// MARK: - Scrolling title

/// Text that scrolls right-to-left and back when it doesn't fit, pausing at both ends.
struct MarqueeText: View {
    let text: String
    let font: Font
    let color: Color
    let height: CGFloat
    let enabled: Bool

    @State private var textWidth: CGFloat = 0
    @State private var startedAt = Date()

    var body: some View {
        GeometryReader { geo in
            let overflow = max(0, textWidth - geo.size.width)
            let scrolls = enabled && overflow > 1
            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !scrolls)) { tl in
                let x = scrolls ? Self.offset(t: tl.date.timeIntervalSince(startedAt), overflow: overflow) : 0
                label
                    .fixedSize()
                    .offset(x: -x)
            }
            .frame(width: geo.size.width, height: height, alignment: .leading)
            .clipped()
            .mask(
                LinearGradient(stops: [
                    .init(color: scrolls ? .clear : .black, location: 0),
                    .init(color: .black, location: scrolls ? 0.05 : 0),
                    .init(color: .black, location: scrolls ? 0.93 : 1),
                    .init(color: scrolls ? .clear : .black, location: 1),
                ], startPoint: .leading, endPoint: .trailing)
            )
            .overlay(alignment: .leading) {
                // invisible copy to measure the natural width
                label.fixedSize().hidden()
                    .background(GeometryReader { g in
                        Color.clear.preference(key: TextWidthKey.self, value: g.size.width)
                    })
            }
        }
        .frame(height: height)
        .onPreferenceChange(TextWidthKey.self) { textWidth = $0 }
        .onChange(of: text) { _, _ in startedAt = Date() }
    }

    private var label: some View {
        Text(text).font(font).foregroundStyle(color).lineLimit(1)
    }

    static func offset(t: TimeInterval, overflow: CGFloat) -> CGFloat {
        let speed = 32.0                         // points per second
        let travel = max(0.6, Double(overflow) / speed)
        let pause = 1.8
        let cycle = 2 * (pause + travel)
        let p = t.truncatingRemainder(dividingBy: cycle)
        func ease(_ x: Double) -> Double { x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2 }
        let o = Double(overflow)
        if p < pause { return 0 }
        if p < pause + travel { return CGFloat(ease((p - pause) / travel) * o) }
        if p < 2 * pause + travel { return CGFloat(o) }
        return CGFloat((1 - ease((p - 2 * pause - travel) / travel)) * o)
    }
}

private struct TextWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

// MARK: - Meeting mode

struct CallAppIcon: View {
    @ObservedObject var meeting: MeetingDetector
    @ObservedObject var driver: SpectrumDriver
    let size: CGFloat
    let corner: CGFloat
    let ring: Bool

    var body: some View {
        let level = CGFloat(min(1, driver.level * 1.6))
        ZStack {
            if let icon = meeting.app?.icon {
                Image(nsImage: icon).resizable().aspectRatio(contentMode: .fit)
            } else {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.2, green: 0.8, blue: 0.5), Color(red: 0.1, green: 0.55, blue: 0.45)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: "phone.fill")
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            Circle()
                .fill(meeting.micMuted ? Color.red : Accent.meeting.primary)
                .frame(width: size * 0.3, height: size * 0.3)
                .overlay(Circle().stroke(.black, lineWidth: max(1, size * 0.05)))
                .offset(x: size * 0.06, y: size * 0.06)
        }
        .background {
            if ring {
                RoundedRectangle(cornerRadius: corner + 4, style: .continuous)
                    .stroke(Accent.meeting.primary.opacity(0.35 + 0.6 * level), lineWidth: 2)
                    .padding(-4 - 3 * level)
                    .blur(radius: 1)
            }
        }
    }
}

struct MeetingCollapsedContent: View {
    @ObservedObject var meeting: MeetingDetector
    @ObservedObject var settings: AppSettings
    let driver: SpectrumDriver
    let notchSize: CGSize

    var body: some View {
        let h = notchSize.height
        let wing = Layout.wingWidth(notchHeight: h)
        HStack(spacing: 0) {
            CallAppIcon(meeting: meeting, driver: driver, size: h - 12, corner: 6, ring: false)
                .frame(width: wing)
            Spacer(minLength: notchSize.width)
            Group {
                if meeting.micMuted {
                    Image(systemName: "mic.slash.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.red)
                } else {
                    SpectrumBars(driver: driver, count: settings.notchBarCount, accent: .meeting,
                                 style: .centered, spacing: 2.5, glow: false)
                        .frame(width: wing - 14, height: h - 12)
                }
            }
            .frame(width: wing)
        }
        .padding(.horizontal, Layout.topRadius)
        .frame(height: h)
    }
}

struct MeetingExpandedContent: View {
    @ObservedObject var meeting: MeetingDetector
    @ObservedObject var settings: AppSettings
    @ObservedObject var player: NowPlayingModel
    let driver: SpectrumDriver
    let notchHeight: CGFloat
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: notchHeight)

            HStack(spacing: 14) {
                CallAppIcon(meeting: meeting, driver: driver, size: 46, corner: 11, ring: true)
                    .frame(width: 50, height: 50)
                VStack(alignment: .leading, spacing: 3) {
                    Text(meeting.micMuted ? "You're muted" : "On a call")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.opacity)
                    HStack(spacing: 6) {
                        Text(meeting.displayName)
                        if settings.showCallTimer, let start = meeting.startedAt {
                            Text("·")
                            TimelineView(.periodic(from: .now, by: 1)) { tl in
                                Text(Self.duration(tl.date.timeIntervalSince(start)))
                                    .monospacedDigit()
                            }
                        }
                    }
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.6))
                }
                Spacer(minLength: 0)
                LivePill(muted: meeting.micMuted)
            }
            .frame(height: 50)
            .padding(.top, 10)
            .stagger(appeared, index: 0)

            SpectrumBars(driver: driver, count: settings.barCount, accent: .meeting,
                         style: .centered, spacing: settings.barCount > 40 ? 2 : 3, glow: true)
                .frame(height: 30)
                .padding(.top, 10)
                .opacity(meeting.micMuted ? 0.55 : 1)
                .stagger(appeared, index: 1)

            meetingControls
                .frame(height: 44)
                .padding(.top, 10)
                .stagger(appeared, index: 2)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
        .frame(width: settings.cardSize.width + 2 * Layout.topRadius,
               height: notchHeight + Layout.panelBody, alignment: .top)
        .background(alignment: .bottom) {
            Ellipse().fill(Accent.meeting.primary)
                .frame(width: settings.cardSize.width * 0.9, height: 120)
                .blur(radius: 50).opacity(0.18).offset(y: 70)
        }
        .onAppear { appeared = true }
    }

    @ViewBuilder private var meetingControls: some View {
        let row = HStack(spacing: 22) {
            if meeting.canMute {
                GlassCircleButton(symbol: meeting.micMuted ? "mic.slash.fill" : "mic.fill", diameter: 44, iconSize: 17,
                                  prominent: true, tint: meeting.micMuted ? .red : Accent.meeting.primary, bounce: 0) {
                    meeting.toggleMute()
                }
                .help(meeting.micMuted ? "Unmute microphone" : "Mute microphone")
            }
            if meeting.app?.bundleID != nil {
                GlassCircleButton(symbol: "arrow.up.forward.app.fill", diameter: 36, iconSize: 13,
                                  prominent: false, tint: .white, bounce: 0) {
                    meeting.openCallApp()
                }
                .help("Open \(meeting.displayName)")
            }
            if player.hasTrack {
                GlassCircleButton(symbol: player.isPlaying ? "pause.fill" : "music.note", diameter: 36, iconSize: 13,
                                  prominent: false, tint: .white, bounce: 0) {
                    player.togglePlayPause()
                }
                .help(player.isPlaying ? "Pause music" : "Resume \(player.title)")
            }
        }
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 18) { row }
        } else {
            row
        }
    }

    static func duration(_ s: TimeInterval) -> String {
        let t = Int(max(0, s))
        return t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60)
                         : String(format: "%d:%02d", t / 60, t % 60)
    }
}

struct LivePill: View {
    let muted: Bool
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(muted ? Color.red : Accent.meeting.primary)
                .frame(width: 7, height: 7)
                .scaleEffect(pulse ? 1.25 : 0.85)
                .opacity(pulse ? 1 : 0.6)
            Text(muted ? "MUTED" : "LIVE")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(0.8)
        }
        .foregroundStyle(.white.opacity(0.9))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(.white.opacity(0.08)))
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

// MARK: - "Something else is playing" artwork

struct AudioArtwork: View {
    let size: CGFloat
    let corner: CGFloat
    let tint: Color

    var body: some View {
        ZStack {
            LinearGradient(colors: [tint.opacity(0.55), tint.opacity(0.18)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: "waveform")
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(.white)
                .symbolEffect(.variableColor.iterative, options: .repeating)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

// MARK: - Tap gesture feedback

struct GestureFlash: Equatable {
    let side: TapDetector.Side
    let id = UUID()
}

struct GestureFlashView: View {
    let flash: GestureFlash?
    let notchSize: CGSize
    let tint: Color

    var body: some View {
        let wing = Layout.wingWidth(notchHeight: notchSize.height)
        HStack(spacing: 0) {
            slot(.left).frame(width: wing)
            Spacer(minLength: notchSize.width)
            slot(.right).frame(width: wing)
        }
        .padding(.horizontal, Layout.topRadius)
        .frame(height: notchSize.height)
        .allowsHitTesting(false)
    }

    @ViewBuilder private func slot(_ side: TapDetector.Side) -> some View {
        ZStack {
            if let f = flash, f.side == side {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.black)
                    Image(systemName: side == .right ? "forward.fill" : "backward.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(tint)
                        .shadow(color: tint.opacity(0.8), radius: 6)
                }
                .frame(width: notchSize.height - 6, height: notchSize.height - 8)
                .id(f.id)
                .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: flash)
    }
}

extension Color {
    /// Mixes the color with white (works on macOS 14, unlike Color.mix).
    func blended(withWhite fraction: CGFloat) -> Color {
        guard let c = NSColor(self).usingColorSpace(.sRGB),
              let m = c.blended(withFraction: fraction, of: .white) else { return self }
        return Color(nsColor: m)
    }
}
