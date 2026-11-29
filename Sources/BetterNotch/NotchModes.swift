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

                // Plasma strands
                for strand in 0..<3 {
                    let seed = UInt64(truncatingIfNeeded: Int(t * 24) * 31 + strand * 977)
                    var rng = SeededRandom(seed: seed)
                    let amp = (1.2 + 3.6 * energy) * (strand == 0 ? 1 : 0.7)
                    var path = Path()
                    for i in pts.indices {
                        let fi = Double(i)
                        let fs = Double(strand)
                        let a1: Double = fi * 0.33 + t * (7 + fs * 3) + fs * 2.1
                        let a2: Double = fi * 0.91 - t * 11
                        let wave: Double = sin(a1) * 0.55 + sin(a2) * 0.25
                        let jitter: Double = rng.range(-0.35, 0.35)
                        let d: Double = amp * (0.45 + wave + jitter)
                        let p = CGPoint(x: pts[i].x + normals[i].dx * d, y: pts[i].y + normals[i].dy * d)
                        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    }
                    let color = strand == 1 ? second : main
                    ctx.drawLayer { l in
                        l.addFilter(.blur(radius: 4 + 3 * energy))
                        l.stroke(path, with: .color(color.opacity(0.75)), lineWidth: 3.5)
                    }
                    ctx.stroke(path, with: .color(color.opacity(0.9)),
                               style: StrokeStyle(lineWidth: strand == 0 ? 1.4 : 0.9, lineCap: .round, lineJoin: .round))
                }

                // Two currents racing along the edge (ping-pong), faster with the music
                let speed = 0.9 + 2.6 * energy
                for k in 0..<2 {
                    let phase = sin(t * speed + Double(k) * .pi) * 0.5 + 0.5
                    let head = Int(phase * Double(pts.count - 1))
                    let dir = cos(t * speed + Double(k) * .pi) >= 0 ? -1 : 1
                    for trail in stride(from: 16, through: 0, by: -1) {
                        let idx = min(max(head + dir * trail, 0), pts.count - 1)
                        let f = 1 - Double(trail) / 17
                        let r = 0.6 + 2.6 * f
                        let rect = CGRect(x: pts[idx].x - r, y: pts[idx].y - r, width: 2 * r, height: 2 * r)
                        ctx.fill(Path(ellipseIn: rect), with: .color((k == 0 ? main : second).opacity(0.25 + 0.6 * f)))
                    }
                    let hp = pts[head]
                    ctx.drawLayer { l in
                        l.addFilter(.blur(radius: 6))
                        l.fill(Path(ellipseIn: CGRect(x: hp.x - 6, y: hp.y - 6, width: 12, height: 12)), with: .color(.white))
                    }
                    ctx.fill(Path(ellipseIn: CGRect(x: hp.x - 2.2, y: hp.y - 2.2, width: 4.4, height: 4.4)), with: .color(.white))
                    sparks.emitIfBeat(at: hp, normal: normals[head], energy: energy, time: t, color: k == 0 ? main : second)
                }

                // Sparks
                sparks.update(time: t)
                for s in sparks.particles {
                    let a = max(0, s.life)
                    let tail = CGPoint(x: s.p.x - s.v.dx * 0.025, y: s.p.y - s.v.dy * 0.025)
                    var line = Path()
                    line.move(to: tail)
                    line.addLine(to: s.p)
                    ctx.stroke(line, with: .color(s.color.opacity(a)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                    ctx.stroke(line, with: .color(.white.opacity(a * 0.8)), style: StrokeStyle(lineWidth: 0.6, lineCap: .round))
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
        guard energy > 0.7, energy - lastEnergy > 0.04 || t - lastEmit > 0.45, t - lastEmit > 0.12 else { return }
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
                CallAppIcon(meeting: meeting, driver: driver, size: 54, corner: 13, ring: true)
                    .frame(width: 58, height: 58)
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
            .frame(height: 58)
            .padding(.top, 12)
            .stagger(appeared, index: 0)

            SpectrumBars(driver: driver, count: settings.barCount, accent: .meeting,
                         style: .centered, spacing: settings.barCount > 40 ? 2 : 3, glow: true)
                .frame(height: 38)
                .padding(.top, 14)
                .opacity(meeting.micMuted ? 0.55 : 1)
                .stagger(appeared, index: 1)

            meetingControls
                .frame(height: 50)
                .padding(.top, 12)
                .stagger(appeared, index: 2)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 18)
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
                GlassCircleButton(symbol: meeting.micMuted ? "mic.slash.fill" : "mic.fill", diameter: 50, iconSize: 19,
                                  prominent: true, tint: meeting.micMuted ? .red : Accent.meeting.primary, bounce: 0) {
                    meeting.toggleMute()
                }
                .help(meeting.micMuted ? "Unmute microphone" : "Mute microphone")
            }
            if meeting.app?.bundleID != nil {
                GlassCircleButton(symbol: "arrow.up.forward.app.fill", diameter: 42, iconSize: 15,
                                  prominent: false, tint: .white, bounce: 0) {
                    meeting.openCallApp()
                }
                .help("Open \(meeting.displayName)")
            }
            if player.hasTrack {
                GlassCircleButton(symbol: player.isPlaying ? "pause.fill" : "music.note", diameter: 42, iconSize: 15,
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
