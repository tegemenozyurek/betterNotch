import SwiftUI

// MARK: - Shape

/// Notch shape: top corners curve outward into the menu bar, bottom corners are rounded.
struct NotchShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set { topRadius = newValue.first; bottomRadius = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        let t = topRadius, b = min(bottomRadius, h / 2)
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addQuadCurve(to: CGPoint(x: t, y: t), control: CGPoint(x: t, y: 0))
        p.addLine(to: CGPoint(x: t, y: h - b))
        p.addQuadCurve(to: CGPoint(x: t + b, y: h), control: CGPoint(x: t, y: h))
        p.addLine(to: CGPoint(x: w - t - b, y: h))
        p.addQuadCurve(to: CGPoint(x: w - t, y: h - b), control: CGPoint(x: w - t, y: h))
        p.addLine(to: CGPoint(x: w - t, y: t))
        p.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - t, y: 0))
        p.closeSubpath()
        return p
    }
}

/// The notch's visible outline only (sides and bottom), without the top edge or ears,
/// so the neon never draws a line along the top of the screen.
struct NotchOutline: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set { topRadius = newValue.first; bottomRadius = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        let t = topRadius, b = min(bottomRadius, h / 2)
        let start = min(t + 2, h - b)
        var p = Path()
        p.move(to: CGPoint(x: t, y: start))
        p.addLine(to: CGPoint(x: t, y: h - b))
        p.addQuadCurve(to: CGPoint(x: t + b, y: h), control: CGPoint(x: t, y: h))
        p.addLine(to: CGPoint(x: w - t - b, y: h))
        p.addQuadCurve(to: CGPoint(x: w - t, y: h - b), control: CGPoint(x: w - t, y: h))
        p.addLine(to: CGPoint(x: w - t, y: start))
        return p
    }
}

// MARK: - Accent

struct Accent {
    let primary: Color
    let palette: [Color]
    let rainbow: Bool

    func barColor(_ i: Int, of n: Int) -> Color {
        guard rainbow else { return primary }
        return Color(hue: 0.85 * Double(i) / Double(max(n - 1, 1)), saturation: 0.75, brightness: 1)
    }

    static func resolve(_ settings: AppSettings, _ player: NowPlayingModel) -> Accent {
        switch settings.accentSource {
        case .artwork:
            return Accent(primary: player.tint, palette: player.palette, rainbow: false)
        case .custom:
            let c = settings.customAccent
            return Accent(primary: c, palette: [c, c.hueShifted(0.09), c.hueShifted(-0.06)], rainbow: false)
        case .rainbow:
            let hues = stride(from: 0.0, to: 1.0, by: 1.0 / 7.0).map { Color(hue: $0, saturation: 0.8, brightness: 1) }
            return Accent(primary: Color(hue: 0.9, saturation: 0.7, brightness: 1), palette: hues, rainbow: true)
        }
    }
}

// MARK: - Root

struct NotchRootView: View {
    @ObservedObject var state: NotchState
    @ObservedObject var player: NowPlayingModel
    @ObservedObject var settings: AppSettings
    @ObservedObject var meeting: MeetingDetector
    let driver: SpectrumDriver
    var forceMode: NotchMode? = nil   // the Settings preview can pin a mode
    @Namespace private var ns
    /// True while the notch is growing or shrinking. Glow lines and style effects step
    /// aside during the morph and come back once the shape has settled.
    @State private var morphing = false
    @State private var morphToken = 0
    /// The open/close morph runs in two stages with their own animations:
    /// opening widens first then drops down; closing lifts first then narrows.
    @State private var wide = false
    @State private var tall = false

    private var mode: NotchMode {
        if let forceMode { return forceMode }
        if settings.meetingMode && meeting.isActive { return .meeting }
        if player.hasTrack && player.isPlaying { return .music }
        // Paused song + other audio (a video, a call…): don't pretend the old song is playing
        if state.audioActive { return .audio }
        if player.hasTrack && settings.keepVisibleWhenPaused { return .music }
        return .idle
    }

    private var wingsVisible: Bool { !state.isExpanded && mode != .idle }

    var body: some View {
        let n = state.fittedNotchSize(settings)
        let wing = Layout.wingWidth(notchHeight: n.height)
        let expanded = state.isExpanded
        let electric = settings.collapsedStyle.isSlim
        let sideWidth = electric ? Layout.electricWing : wing
        let collapsedWidth = n.width + (wingsVisible ? 2 * sideWidth : 0)
        let width = wide ? max(settings.cardSize.width, collapsedWidth) : collapsedWidth
        let height = tall ? n.height + Layout.panelBody : n.height
        let bottomR = tall ? settings.cornerRadius : (wingsVisible ? 12 : 10)
        let shape = NotchShape(topRadius: Layout.topRadius, bottomRadius: bottomR)
        let outline = NotchOutline(topRadius: Layout.topRadius, bottomRadius: bottomR)
        let accent = mode == .meeting ? Accent.meeting : Accent.resolve(settings, player)
        let glowOn = settings.neonEnabled && (wingsVisible || expanded) && !(electric && !expanded) && !morphing
        // On a screen without a notch, don't show a black box while idle.
        let hidden = !state.hasHardwareNotch && !wingsVisible && !expanded
        let frameW = width + 2 * Layout.topRadius

        ZStack(alignment: .top) {
            NeonGlow(driver: driver, settings: settings, palette: accent.palette,
                     shape: outline, active: glowOn, layer: .halo)

            // Fixed, never-animated black base exactly covering the hardware notch:
            // whatever the animation does, the real notch can never peek out.
            if state.hasHardwareNotch {
                NotchShape(topRadius: Layout.topRadius, bottomRadius: 10)
                    .fill(Color.black)
                    // as wide as the fitted notch (which already includes a bleed), 1 pt shy of its
                    // bottom so its edge sits inside the shape and never shows a seam
                    .frame(width: n.width + 2 * Layout.topRadius, height: n.height - 1)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .transaction { $0.animation = nil }
            }

            NotchSurface(shape: shape, glass: expanded && settings.surfaceStyle == .glass,
                         notchHeight: n.height, totalHeight: height, tint: accent.primary)

            ZStack(alignment: .top) {
                if expanded {
                    if mode == .meeting {
                        MeetingExpandedContent(meeting: meeting, settings: settings, player: player,
                                               driver: driver, notchHeight: n.height)
                            .transition(.contentSwap)
                    } else {
                        ExpandedContent(state: state, player: player, settings: settings, driver: driver,
                                        accent: accent, notchHeight: n.height, audioOnly: mode == .audio, ns: ns)
                            .transition(.contentSwap)
                    }
                } else if wingsVisible && !electric {
                    Group {
                        if mode == .meeting {
                            MeetingCollapsedContent(meeting: meeting, settings: settings, driver: driver, notchSize: n)
                        } else {
                            CollapsedContent(player: player, settings: settings, driver: driver, accent: accent,
                                             notchSize: n, audioOnly: mode == .audio, ns: ns)
                        }
                    }
                    .transition(.contentSwap)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipShape(shape)

            if settings.neonRim {
                NeonGlow(driver: driver, settings: settings, palette: accent.palette,
                         shape: outline, active: glowOn, layer: .rim)
            }


            if !expanded && !electric {
                GestureFlashView(flash: state.flash, notchSize: n, tint: accent.primary)
            }
        }
        // Every animated frame is clamped to the notch's size: springs can briefly combine and
        // undershoot, and the shape must never get smaller than the physical notch.
        .modifier(ClampedFrame(width: frameW, height: height,
                               minWidth: n.width + 2 * Layout.topRadius, minHeight: n.height))
        // Overlay: the lightning reaches outside the notch but must not affect its layout
        .overlay(alignment: .top) {
            if electric && !expanded && !morphing {
                Group {
                    if settings.collapsedStyle == .spiral {
                        SpiralElectric(driver: driver, intensity: settings.electricIntensity,
                                       bodyWidth: width, height: n.height, radius: bottomR,
                                       active: wingsVisible, useLevel: mode == .meeting)
                    } else if settings.collapsedStyle == .smoke {
                        SmokeView(driver: driver, palette: accent.palette, intensity: settings.electricIntensity,
                                  bodyWidth: width, height: n.height, active: wingsVisible, useLevel: mode == .meeting)
                    } else if settings.collapsedStyle == .liquid {
                        LiquidDrops(driver: driver, palette: accent.palette, intensity: settings.electricIntensity,
                                    bodyWidth: width, height: n.height, active: wingsVisible, useLevel: mode == .meeting)
                    } else {
                        ElectricOutline(driver: driver, palette: accent.palette, intensity: settings.electricIntensity,
                                        bodyWidth: width, height: n.height, radius: bottomR,
                                        active: wingsVisible, useLevel: mode == .meeting)
                    }
                }
                .frame(width: frameW + 2 * ElectricOutline.margin + 40, height: n.height + 90, alignment: .top)
                .fixedSize()
                .transition(.asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.4)),
                                        removal: .opacity.animation(.easeIn(duration: 0.1))))
            }
        }
        .opacity(hidden ? 0 : 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        // Wings appearing/disappearing (the open/close morph is driven explicitly below)
        .animation(.spring(response: 0.5, dampingFraction: 1.0), value: wingsVisible)
        .animation(.spring(response: 0.45, dampingFraction: 1.0), value: settings.collapsedStyle)
        .animation(.easeInOut(duration: 0.35), value: mode)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: settings.cardSize)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: settings.cornerRadius)
        .environment(\.colorScheme, .dark)
        .onAppear { wide = expanded; tall = expanded }
        .onChange(of: expanded) { _, isOpen in morph(open: isOpen) }
    }
}

/// A frame whose animated size can never go below a minimum (applied on every frame).
struct ClampedFrame: ViewModifier, Animatable {
    var width: CGFloat
    var height: CGFloat
    let minWidth: CGFloat
    let minHeight: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(width, height) }
        set { width = newValue.first; height = newValue.second }
    }

    func body(content: Content) -> some View {
        content.frame(width: max(width, minWidth), height: max(height, minHeight))
    }
}

extension NotchRootView {
    fileprivate func morph(open: Bool) {
        morphToken += 1
        let token = morphToken
        // Effects step aside instantly, without animating anything else
        var quiet = Transaction(); quiet.disablesAnimations = true
        withTransaction(quiet) { morphing = true }

        let finish = {
            guard token == morphToken else { return }
            // No animation transaction here: animating this re-renders the panel's content
            // mid-flight (it blinked). The glow and effects fade themselves in.
            var quiet = Transaction(); quiet.disablesAnimations = true
            withTransaction(quiet) { morphing = false }
        }
        if open {
            withAnimation(NotchMotion.widen) { wide = true }
            withAnimation(NotchMotion.drop, completionCriteria: .logicallyComplete) { tall = true } completion: { finish() }
        } else {
            withAnimation(NotchMotion.lift) { tall = false }
            withAnimation(NotchMotion.narrow, completionCriteria: .logicallyComplete) { wide = false } completion: { finish() }
        }
    }
}

/// The panel's fill. Always opaque black over the notch area so the hardware notch never shows.
struct NotchSurface: View {
    let shape: NotchShape
    let glass: Bool
    let notchHeight: CGFloat
    let totalHeight: CGFloat
    let tint: Color

    var body: some View {
        if glass {
            let a = min(0.9, notchHeight / max(totalHeight, 1))
            let fade = LinearGradient(stops: [
                .init(color: .black, location: 0),
                .init(color: .black, location: a),
                .init(color: .black.opacity(0.42), location: min(1, a + 0.24)),
                .init(color: .black.opacity(0.42), location: 1),
            ], startPoint: .top, endPoint: .bottom)
            ZStack {
                if #available(macOS 26.0, *) {
                    Color.clear.glassEffect(.regular.tint(tint.opacity(0.12)), in: shape)
                } else {
                    shape.fill(.ultraThinMaterial)
                }
                fade.clipShape(shape)
            }
        } else {
            shape.fill(Color.black)
        }
    }
}

// MARK: - Neon glow

struct NeonGlow: View {
    enum Layer { case halo, rim }

    @ObservedObject var driver: SpectrumDriver
    @ObservedObject var settings: AppSettings
    let palette: [Color]
    let shape: NotchOutline
    let active: Bool
    let layer: Layer

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !active || !settings.neonFlow)) { tl in
            let energy: CGFloat = {
                switch settings.neonDriver {
                case .bass: return CGFloat(driver.bass)
                case .level: return min(1, CGFloat(driver.level) * 1.5)
                case .steady: return 0.55
                }
            }()
            let e = active ? (0.32 + 0.68 * min(1, energy)) * settings.neonIntensity : 0
            let spread = settings.neonSpread
            let t = tl.date.timeIntervalSinceReferenceDate
            let angle = settings.neonFlow ? Angle.degrees((t * 70 * settings.neonFlowSpeed).truncatingRemainder(dividingBy: 360)) : .zero
            let gradient = AngularGradient(colors: palette + [palette.first ?? .white], center: .center, angle: angle)

            switch layer {
            case .halo:
                ZStack {
                    shape.stroke(gradient, style: StrokeStyle(lineWidth: 16 * spread, lineCap: .round))
                        .blur(radius: 24 * spread)
                        .opacity(0.55 * e)
                    shape.stroke(gradient, style: StrokeStyle(lineWidth: 6 * spread, lineCap: .round))
                        .blur(radius: 8 * spread)
                        .opacity(0.9 * e)
                }
            case .rim:
                shape.stroke(gradient, style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                    .opacity(active ? min(1, 0.25 + 0.75 * e) : 0)
                    .blur(radius: 0.3)
            }
        }
        .allowsHitTesting(false)
        .animation(active ? .easeOut(duration: 0.4) : .easeIn(duration: 0.1), value: active)
    }
}

// MARK: - Collapsed

struct CollapsedContent: View {
    @ObservedObject var player: NowPlayingModel
    @ObservedObject var settings: AppSettings
    let driver: SpectrumDriver
    let accent: Accent
    let notchSize: CGSize
    var audioOnly = false
    let ns: Namespace.ID

    var body: some View {
        let h = notchSize.height
        let wing = Layout.wingWidth(notchHeight: h)
        HStack(spacing: 0) {
            Group {
                if audioOnly {
                    AudioArtwork(size: h - 10, corner: 6, tint: accent.primary)
                        .matchedGeometryEffect(id: "art", in: ns)
                } else if settings.showArtworkInNotch {
                    PulsingArtwork(driver: driver, image: player.artwork, tint: accent.primary,
                                   size: h - 10, corner: 6, pulse: settings.artworkPulse ? 0.07 : 0, glow: false)
                        .matchedGeometryEffect(id: "art", in: ns)
                }
            }
            .frame(width: wing)
            Spacer(minLength: notchSize.width)
            Group {
                if settings.showVisualizerInNotch {
                    SpectrumBars(driver: driver, count: settings.notchBarCount, accent: accent,
                                 style: settings.visualizerStyle == .dots ? .centered : settings.visualizerStyle,
                                 spacing: 2.5, glow: false)
                        .frame(width: wing - 14, height: h - 12)
                }
            }
            .frame(width: wing)
        }
        .padding(.horizontal, Layout.topRadius)
        .frame(height: h)
    }
}

// MARK: - Expanded

struct ExpandedContent: View {
    @ObservedObject var state: NotchState
    @ObservedObject var player: NowPlayingModel
    @ObservedObject var settings: AppSettings
    let driver: SpectrumDriver
    let accent: Accent
    let notchHeight: CGFloat
    var audioOnly = false
    let ns: Namespace.ID
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: notchHeight)

            HStack(spacing: 14) {
                Group {
                    if audioOnly {
                        AudioArtwork(size: 50, corner: 12, tint: accent.primary)
                    } else {
                        PulsingArtwork(driver: driver, image: player.artwork, tint: accent.primary,
                                       size: 50, corner: 12, pulse: settings.artworkPulse ? 0.05 : 0, glow: true)
                    }
                }
                .matchedGeometryEffect(id: "art", in: ns)

                VStack(alignment: .leading, spacing: 3) {
                    MarqueeText(text: title, font: .system(size: 15, weight: .semibold, design: .rounded),
                                color: .white, height: 20, enabled: settings.scrollingTitles)
                        .id("t-\(title)")
                        .transition(.push(from: .bottom).combined(with: .opacity))
                    if settings.showArtist || !player.hasTrack || audioOnly {
                        MarqueeText(text: subtitle, font: .system(size: 12.5, weight: .medium, design: .rounded),
                                    color: .white.opacity(0.6), height: 17, enabled: settings.scrollingTitles)
                            .id("a-\(subtitle)")
                            .transition(.push(from: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.spring(response: 0.4, dampingFraction: 0.85), value: player.title)

                Spacer(minLength: 0)

                if settings.showSourceIcon, let icon = player.sourceIcon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 18, height: 18)
                        .opacity(0.85)
                }
            }
            .frame(height: 50)
            .padding(.top, 10)
            .stagger(appeared, index: 0)

            SpectrumBars(driver: driver, count: settings.barCount, accent: accent,
                         style: settings.visualizerStyle, spacing: settings.barCount > 40 ? 2 : 3, glow: true)
                .frame(height: 30)
                .padding(.top, 10)
                .stagger(appeared, index: 1)

            ControlsRow(player: player, tint: accent.primary)
                .frame(height: 44)
                .padding(.top, 10)
                .stagger(appeared, index: 2)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
        .frame(width: settings.cardSize.width + 2 * Layout.topRadius,
               height: notchHeight + Layout.panelBody, alignment: .top)
        .background(alignment: .bottom) {
            // soft accent light rising from the bottom of the panel
            Ellipse()
                .fill(accent.primary)
                .frame(width: settings.cardSize.width * 0.9, height: 120)
                .blur(radius: 50)
                .opacity(0.22)
                .offset(y: 70)
                .animation(.easeInOut(duration: 0.8), value: player.tint)
        }
        .onAppear { appeared = true }
    }

    private var title: String {
        if audioOnly { return "Something's playing" }
        return player.hasTrack ? player.title : "Nothing playing"
    }

    private var subtitle: String {
        if let err = state.audioError { return err }
        if audioOnly { return player.hasTrack ? "System audio · \(player.title) paused" : "System audio" }
        if player.hasTrack { return player.artist }
        return state.audioActive ? "System audio" : "Play something and watch it dance"
    }
}

// MARK: - Controls

struct ControlsRow: View {
    @ObservedObject var player: NowPlayingModel
    let tint: Color
    @State private var prevTick = 0
    @State private var nextTick = 0

    var body: some View {
        let row = HStack(spacing: 22) {
            GlassCircleButton(symbol: "backward.fill", diameter: 36, iconSize: 13,
                              prominent: false, tint: tint, bounce: prevTick) {
                prevTick += 1
                player.previous()
            }
            GlassCircleButton(symbol: player.isPlaying ? "pause.fill" : "play.fill", diameter: 44, iconSize: 18,
                              prominent: true, tint: tint, bounce: 0) {
                player.togglePlayPause()
            }
            GlassCircleButton(symbol: "forward.fill", diameter: 36, iconSize: 13,
                              prominent: false, tint: tint, bounce: nextTick) {
                nextTick += 1
                player.next()
            }
        }
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 18) { row }
        } else {
            row
        }
    }
}

struct GlassCircleButton: View {
    let symbol: String
    let diameter: CGFloat
    let iconSize: CGFloat
    let prominent: Bool
    let tint: Color
    let bounce: Int
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: iconSize, weight: .bold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: bounce)
                .frame(width: diameter, height: diameter)
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleStyle())
        .modifier(CircleGlass(prominent: prominent, tint: tint))
        .scaleEffect(hovering ? 1.08 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: hovering)
        .onHover { hovering = $0 }
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.86 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

struct CircleGlass: ViewModifier {
    let prominent: Bool
    let tint: Color

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.glassEffect(
                prominent ? .regular.tint(tint.opacity(0.55)).interactive() : .regular.interactive(),
                in: Circle())
        } else {
            content.background(prominent ? tint.opacity(0.45) : .white.opacity(0.12), in: Circle())
        }
    }
}

// MARK: - Artwork

struct PulsingArtwork: View {
    @ObservedObject var driver: SpectrumDriver
    let image: NSImage?
    let tint: Color
    let size: CGFloat
    let corner: CGFloat
    let pulse: CGFloat
    let glow: Bool

    var body: some View {
        let bass = CGFloat(driver.bass)
        ArtworkView(image: image, size: size, corner: corner)
            .scaleEffect(1 + pulse * bass)
            .shadow(color: glow ? tint.opacity(0.3 + 0.45 * bass) : .clear, radius: 8 + 10 * bass, y: 3)
    }
}

struct ArtworkView: View {
    let image: NSImage?
    let size: CGFloat
    let corner: CGFloat

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .id(ObjectIdentifier(image))
                    .transition(.opacity.combined(with: .scale(scale: 1.15)))
            } else {
                LinearGradient(colors: [.white.opacity(0.18), .white.opacity(0.06)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .animation(.easeInOut(duration: 0.45), value: image.map(ObjectIdentifier.init))
    }
}

// MARK: - Spectrum (real FFT data)

struct SpectrumBars: View {
    @ObservedObject var driver: SpectrumDriver
    let count: Int
    let accent: Accent
    let style: VisualizerStyle
    let spacing: CGFloat
    let glow: Bool

    var body: some View {
        let bands = driver.resampled(count)
        Canvas { ctx, size in
            let n = CGFloat(count)
            let barW = max(1.5, (size.width - spacing * (n - 1)) / n)
            for i in 0..<count {
                let v = CGFloat(bands[i])
                let color = accent.barColor(i, of: count)
                let x = CGFloat(i) * (barW + spacing)

                switch style {
                case .dots:
                    let step = barW + spacing * 0.8
                    let total = max(1, Int(size.height / step))
                    let lit = Int((v * CGFloat(total)).rounded())
                    for k in 0..<total {
                        let y = size.height - CGFloat(k + 1) * step + spacing * 0.4
                        let r = CGRect(x: x, y: y, width: barW, height: barW)
                        ctx.fill(Path(ellipseIn: r), with: .color(color.opacity(k < lit ? 0.95 : 0.12)))
                    }
                case .centered, .bottom:
                    let h = max(barW, v * size.height)
                    let y = style == .centered ? (size.height - h) / 2 : size.height - h
                    let rect = CGRect(x: x, y: y, width: barW, height: h)
                    let shading = GraphicsContext.Shading.linearGradient(
                        Gradient(colors: style == .centered ? [color, color.opacity(0.55), color]
                                                            : [color, color.opacity(0.45)]),
                        startPoint: CGPoint(x: rect.midX, y: rect.minY),
                        endPoint: CGPoint(x: rect.midX, y: rect.maxY))
                    var c = ctx
                    c.opacity = 0.5 + 0.5 * Double(v)
                    c.fill(Path(roundedRect: rect, cornerRadius: barW / 2), with: shading)
                }
            }
        }
        .shadow(color: glow ? accent.primary.opacity(0.45) : .clear, radius: 6)
    }
}

// MARK: - Transitions

extension View {
    func stagger(_ appeared: Bool, index: Int) -> some View {
        self
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 6)
            .animation(.spring(duration: 0.5, bounce: 0).delay(0.46 + 0.06 * Double(index)),
                       value: appeared)
    }
}

struct BlurFadeModifier: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        content.blur(radius: active ? 6 : 0).opacity(active ? 0 : 1)
    }
}

extension AnyTransition {
    static var blurFade: AnyTransition {
        .modifier(active: BlurFadeModifier(active: true), identity: BlurFadeModifier(active: false))
    }

    /// Content fades in once the shape has mostly grown, and gets out of the way fast when closing.
    static var contentSwap: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: ContentInModifier(active: true), identity: ContentInModifier(active: false))
                .animation(.easeOut(duration: 0.32).delay(0.42)),
            removal: .opacity.animation(.easeIn(duration: 0.12)))
    }
}

struct ContentInModifier: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        content
            .scaleEffect(active ? 0.97 : 1, anchor: .top)
            .opacity(active ? 0 : 1)
    }
}

enum NotchMotion {
    struct Phase: Equatable {
        let expanded: Bool
        let wings: Bool
    }

    // Opening: widen first, then drop down with a soft settle.
    static let widen = Animation.spring(duration: 0.56, bounce: 0.06)
    static let drop = Animation.spring(duration: 0.82, bounce: 0.1).delay(0.14)
    // Closing: lift first, then narrow back into the notch (no bounce: never smaller than the notch).
    static let lift = Animation.spring(duration: 0.56, bounce: 0)
    static let narrow = Animation.spring(duration: 0.52, bounce: 0).delay(0.16)
}

extension Color {
    func hueShifted(_ delta: Double) -> Color {
        guard let c = NSColor(self).usingColorSpace(.sRGB) else { return self }
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let nh = (h + CGFloat(delta)).truncatingRemainder(dividingBy: 1)
        return Color(hue: Double(nh < 0 ? nh + 1 : nh), saturation: Double(s), brightness: Double(b))
    }
}
