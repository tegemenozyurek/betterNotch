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

/// Small lightning bolts crackling off both sides of the notch, driven by the bass.
struct ElectricArcs: View {
    @ObservedObject var driver: SpectrumDriver
    let palette: [Color]
    let intensity: Double
    let bodyWidth: CGFloat      // width of the black notch body
    let height: CGFloat
    let active: Bool
    let useLevel: Bool

    static let margin: CGFloat = 70

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !active)) { tl in
            Canvas { ctx, size in
                guard active else { return }
                let t = tl.date.timeIntervalSinceReferenceDate
                let raw = useLevel ? min(1, Double(driver.level) * 1.6) : Double(driver.bass)
                let energy = (0.2 + 0.8 * raw) * intensity
                let frame = Int(t * 20)
                let leftEdge = (size.width - bodyWidth) / 2
                let rightEdge = leftEdge + bodyWidth

                for (sideIndex, side) in [-1.0, 1.0].enumerated() {
                    let edge = side < 0 ? leftEdge : rightEdge
                    let bolts = max(1, Int((1 + 3 * energy).rounded()))
                    for b in 0..<bolts {
                        let seedA: Int = frame * 977
                        let seedB: Int = b * 131 + sideIndex * 7919 + 1
                        var rng = SeededRandom(seed: UInt64(truncatingIfNeeded: seedA + seedB))
                        if rng.next() > 0.35 + 0.65 * energy { continue }      // flicker
                        let color = palette[(b + sideIndex) % max(palette.count, 1)]
                        let start = CGPoint(x: edge - side * 1, y: rng.range(5, height - 4))
                        let length = (12 + 46 * energy) * rng.range(0.55, 1)
                        let dir = CGVector(dx: side, dy: rng.range(-0.25, 0.95))
                        let path = Self.bolt(from: start, dir: dir, length: length, jitter: 2.5 + 4 * energy, rng: &rng)
                        Self.draw(path, in: &ctx, color: color, strength: energy)
                        if rng.next() < 0.45 * energy {
                            // a smaller branch
                            let branchStart = CGPoint(x: start.x + side * length * 0.4, y: start.y + rng.range(-2, 6))
                            let branch = Self.bolt(from: branchStart, dir: CGVector(dx: side, dy: rng.range(0.3, 1.2)),
                                                   length: length * 0.45, jitter: 2, rng: &rng)
                            Self.draw(branch, in: &ctx, color: color, strength: energy * 0.7)
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }

    private static func bolt(from start: CGPoint, dir: CGVector, length: Double, jitter: Double,
                             rng: inout SeededRandom) -> Path {
        let len = max(0.001, (dir.dx * dir.dx + dir.dy * dir.dy).squareRoot())
        let ux = dir.dx / len, uy = dir.dy / len
        let px = -uy, py = ux
        let steps = 7
        var p = Path()
        p.move(to: start)
        for i in 1...steps {
            let d = length * Double(i) / Double(steps)
            let j = i == steps ? 0 : rng.range(-jitter, jitter)
            p.addLine(to: CGPoint(x: start.x + ux * d + px * j, y: start.y + uy * d + py * j))
        }
        return p
    }

    private static func draw(_ path: Path, in ctx: inout GraphicsContext, color: Color, strength: Double) {
        ctx.drawLayer { l in
            l.addFilter(.blur(radius: 5))
            l.stroke(path, with: .color(color.opacity(0.9 * min(1, strength + 0.3))), lineWidth: 4)
        }
        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
        ctx.stroke(path, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 0.8, lineCap: .round, lineJoin: .round))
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
