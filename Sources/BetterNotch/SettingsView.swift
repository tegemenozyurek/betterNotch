import AppKit
import SwiftUI

// MARK: - Window

final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let host = NSHostingController(rootView: SettingsView(settings: .shared))
            let w = NSWindow(contentViewController: host)
            w.title = "betterNotch"
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.setContentSize(NSSize(width: 900, height: 660))
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

// MARK: - Pages

enum SettingsPage: String, CaseIterable, Identifiable {
    case general, appearance, glow, visualizer, playback, meeting, gestures, advanced, about
    var id: Self { self }

    var title: String {
        switch self {
        case .general: return "General"
        case .appearance: return "Appearance"
        case .glow: return "Neon Glow"
        case .visualizer: return "Visualizer"
        case .playback: return "Playback"
        case .meeting: return "Meeting Mode"
        case .gestures: return "Tap Gestures"
        case .advanced: return "Advanced"
        case .about: return "About"
        }
    }

    var subtitle: String {
        switch self {
        case .general: return "How betterNotch opens, closes and where it lives."
        case .appearance: return "Pick a notch style, colors and the panel's look."
        case .glow: return "The light that hugs your notch and pulses with the bass."
        case .visualizer: return "Tune how the bars react to what you hear."
        case .playback: return "Which player to follow and what to show."
        case .meeting: return "A calm, dedicated look for Meet, Zoom, Discord and other calls."
        case .gestures: return "Double tap beside the trackpad to skip songs."
        case .advanced: return "Fine-tuning and maintenance."
        case .about: return "Your notch, now listening to your music."
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape.fill"
        case .appearance: return "paintbrush.pointed.fill"
        case .glow: return "sparkles"
        case .visualizer: return "waveform"
        case .playback: return "play.fill"
        case .meeting: return "video.fill"
        case .gestures: return "hand.tap.fill"
        case .advanced: return "wrench.and.screwdriver.fill"
        case .about: return "info.circle.fill"
        }
    }

    var colors: [Color] {
        switch self {
        case .general: return [Color(white: 0.6), Color(white: 0.42)]
        case .appearance: return [Color(red: 0.25, green: 0.6, blue: 1), Color(red: 0.2, green: 0.38, blue: 0.95)]
        case .glow: return [Color(red: 1, green: 0.35, blue: 0.65), Color(red: 0.7, green: 0.3, blue: 1)]
        case .visualizer: return [Color(red: 0.62, green: 0.4, blue: 1), Color(red: 0.42, green: 0.3, blue: 0.95)]
        case .playback: return [Color(red: 1, green: 0.38, blue: 0.4), Color(red: 0.92, green: 0.2, blue: 0.35)]
        case .meeting: return [Color(red: 0.3, green: 0.85, blue: 0.5), Color(red: 0.12, green: 0.65, blue: 0.45)]
        case .gestures: return [Color(red: 1, green: 0.66, blue: 0.2), Color(red: 1, green: 0.45, blue: 0.15)]
        case .advanced: return [Color(red: 0.55, green: 0.6, blue: 0.68), Color(red: 0.38, green: 0.42, blue: 0.5)]
        case .about: return [Color(red: 0.25, green: 0.8, blue: 0.9), Color(red: 0.15, green: 0.55, blue: 0.85)]
        }
    }

    var section: AppSettings.Section? {
        switch self {
        case .general: return .general
        case .appearance: return .appearance
        case .glow: return .glow
        case .visualizer: return .visualizer
        case .playback: return .playback
        case .meeting: return .meeting
        case .gestures: return .gestures
        case .advanced: return .advanced
        case .about: return nil
        }
    }

    var preview: Bool { [.appearance, .glow, .visualizer, .general, .meeting, .playback].contains(self) }
}

// MARK: - Root

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @AppStorage("settingsPage") private var page: SettingsPage = .appearance

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(page: $page)
                .frame(width: 220)
            Divider().opacity(0.4)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    PageHeader(page: page)
                    if page.preview {
                        NotchPreview(settings: settings, defaultMode: page == .meeting ? .meeting : .music)
                            .id(page == .meeting)
                    }
                    pageContent
                    if let section = page.section {
                        RestoreButton { withAnimation(.easeInOut(duration: 0.25)) { settings.restore(section) } }
                    }
                }
                .padding(.horizontal, 30)
                .padding(.top, 40)
                .padding(.bottom, 30)
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(page)
                .transition(.opacity.combined(with: .offset(y: 6)))
            }
            .scrollIndicators(.hidden)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(minWidth: 860, minHeight: 620)
        .animation(.easeOut(duration: 0.2), value: page)
    }

    @ViewBuilder private var pageContent: some View {
        switch page {
        case .general: GeneralPage(settings: settings)
        case .appearance: AppearancePage(settings: settings)
        case .glow: GlowPage(settings: settings)
        case .visualizer: VisualizerPage(settings: settings)
        case .playback: PlaybackPage(settings: settings)
        case .meeting: MeetingPage(settings: settings)
        case .gestures: GesturesPage(settings: settings, taps: AppServices.shared.taps)
        case .advanced: AdvancedPage(settings: settings)
        case .about: AboutPage()
        }
    }
}

// MARK: - Sidebar

private struct Sidebar: View {
    @Binding var page: SettingsPage

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 38, height: 38)
                VStack(alignment: .leading, spacing: 1) {
                    Text("betterNotch").font(.system(size: 15, weight: .bold, design: .rounded))
                    Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–")")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 44)
            .padding(.bottom, 16)

            ForEach(SettingsPage.allCases) { p in
                if p == .advanced { Spacer().frame(height: 10) }
                SidebarRow(page: p, selected: page == p) { page = p }
            }
            Spacer()
        }
        .padding(.horizontal, 10)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.regularMaterial)
    }
}

private struct SidebarRow: View {
    let page: SettingsPage
    let selected: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                IconTile(symbol: page.symbol, colors: page.colors, size: 24)
                Text(page.title)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.22) : (hover ? Color.primary.opacity(0.06) : .clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

struct IconTile: View {
    let symbol: String
    let colors: [Color]
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            Image(systemName: symbol)
                .font(.system(size: size * 0.5, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .shadow(color: colors.last?.opacity(0.35) ?? .clear, radius: 2, y: 1)
    }
}

private struct PageHeader: View {
    let page: SettingsPage

    var body: some View {
        HStack(spacing: 14) {
            IconTile(symbol: page.symbol, colors: page.colors, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(page.title).font(.system(size: 24, weight: .bold, design: .rounded))
                Text(page.subtitle).font(.system(size: 13)).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Live preview

/// The real notch UI, rendered under a fake menu bar. Reacts instantly to every setting.
struct NotchPreview: View {
    @ObservedObject var settings: AppSettings
    let defaultMode: NotchMode
    @StateObject private var previewState = NotchState()
    @State private var open = false
    @State private var mode: NotchMode = .music

    var body: some View {
        let services = AppServices.shared
        let height: CGFloat = open ? 330 : 120
        VStack(spacing: 10) {
            ZStack(alignment: .top) {
                LinearGradient(colors: [Color(red: 0.16, green: 0.12, blue: 0.32), Color(red: 0.36, green: 0.2, blue: 0.45),
                                        Color(red: 0.12, green: 0.28, blue: 0.42)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                FakeMenuBar(height: previewState.notchSize.height)
                NotchRootView(state: previewState, player: services.player, settings: settings,
                              meeting: services.meeting, driver: services.driver, forceMode: mode)
                    .allowsHitTesting(open)
            }
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.08)))

            HStack {
                Picker("", selection: $open) {
                    Text("Closed").tag(false)
                    Text("Open").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 160)
                Spacer()
                Picker("", selection: $mode) {
                    Label("Music", systemImage: "music.note").tag(NotchMode.music)
                    Label("Call", systemImage: "phone.fill").tag(NotchMode.meeting)
                }
                .pickerStyle(.segmented)
                .frame(width: 180)
            }
            .labelsHidden()
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: open)
        .onAppear {
            mode = defaultMode
            sync()
        }
        .onChange(of: open) { _, v in previewState.isExpanded = v }
        .onReceive(services.state.$notchSize) { _ in sync() }
        .onReceive(services.state.$audioActive) { previewState.audioActive = $0 }
    }

    private func sync() {
        let real = AppServices.shared.state
        previewState.notchSize = real.hasHardwareNotch ? real.notchSize : CGSize(width: 185, height: 32)
        previewState.hasHardwareNotch = true
        previewState.isExpanded = open
    }
}

private struct FakeMenuBar: View {
    let height: CGFloat

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "apple.logo").font(.system(size: 13, weight: .semibold))
            Text("Finder").font(.system(size: 13, weight: .semibold))
            ForEach(["File", "Edit", "View", "Go"], id: \.self) { Text($0).font(.system(size: 13)) }
            Spacer()
            Image(systemName: "music.note")
            Image(systemName: "wifi")
            Image(systemName: "battery.75percent")
            Text("9:41").font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(.white.opacity(0.9))
        .padding(.horizontal, 16)
        .frame(height: height)
        .background(.white.opacity(0.08))
    }
}

// MARK: - Building blocks

struct SettingsCard<Content: View>: View {
    var title: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title.uppercased())
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
            }
            VStack(spacing: 0) {
                _VariadicView.Tree(DividedLayout()) { content }
            }
            .padding(.horizontal, 16)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.045)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
        }
    }
}

private struct DividedLayout: _VariadicView_MultiViewRoot {
    func body(children: _VariadicView.Children) -> some View {
        let last = children.last?.id
        ForEach(children) { child in
            child.padding(.vertical, 11)
            if child.id != last { Divider().opacity(0.5) }
        }
    }
}

struct Row<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13))
                if let subtitle {
                    Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            trailing
        }
    }
}

struct ToggleRow: View {
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        Row(title: title, subtitle: subtitle) {
            Toggle("", isOn: $isOn).toggleStyle(.switch).labelsHidden().controlSize(.small)
        }
    }
}

struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 0.01
    let format: (Double) -> String

    var body: some View {
        Row(title: title) {
            HStack(spacing: 10) {
                Slider(value: $value, in: range, step: step).frame(width: 220).controlSize(.small)
                Text(format(value))
                    .font(.system(size: 12, design: .rounded)).monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 58, alignment: .trailing)
            }
        }
    }
}

struct MenuRow<T: Hashable & Identifiable>: View {
    let title: String
    var subtitle: String? = nil
    @Binding var selection: T
    let options: [T]
    let label: (T) -> String

    var body: some View {
        Row(title: title, subtitle: subtitle) {
            Picker("", selection: $selection) {
                ForEach(options) { Text(label($0)).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }
}

/// Big visual choice tiles (e.g. Wings vs Electric).
struct ChoiceTiles<T: Hashable & Identifiable, Art: View>: View {
    @Binding var selection: T
    let options: [T]
    let title: (T) -> String
    let detail: (T) -> String
    @ViewBuilder let art: (T) -> Art

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top),
                                 count: min(options.count, 3)), spacing: 12) {
            ForEach(options) { option in
                let selected = option == selection
                Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { selection = option } } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(LinearGradient(colors: [Color(red: 0.18, green: 0.14, blue: 0.32), Color(red: 0.1, green: 0.2, blue: 0.32)],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                            art(option)
                        }
                        .frame(height: 74)
                        Text(title(option)).font(.system(size: 13, weight: .semibold))
                        Text(detail(option)).font(.system(size: 11)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.045)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.06), lineWidth: selected ? 2 : 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct RestoreButton: View {
    let action: () -> Void
    var body: some View {
        HStack {
            Spacer()
            Button(action: action) {
                Label("Restore Defaults", systemImage: "arrow.counterclockwise")
            }
            .controlSize(.regular)
        }
        .padding(.top, 4)
    }
}

private func pct(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }

// MARK: - General

private struct GeneralPage: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        SettingsCard(title: "Startup") {
            ToggleRow(title: "Launch at login", isOn: Binding(get: { settings.launchAtLogin }, set: { settings.launchAtLogin = $0 }))
            ToggleRow(title: "Show menu bar icon",
                      subtitle: settings.showMenuBarIcon ? nil : "Open betterNotch again from Finder to get back here.",
                      isOn: $settings.showMenuBarIcon)
        }
        SettingsCard(title: "Opening & closing") {
            Row(title: "Open the notch on") {
                Picker("", selection: $settings.expandTrigger) {
                    ForEach(ExpandTrigger.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 150)
            }
            if settings.expandTrigger == .hover {
                SliderRow(title: "Hover delay", value: $settings.hoverDelay, range: 0...1, step: 0.05) { String(format: "%.2fs", $0) }
            }
            SliderRow(title: "Close delay", value: $settings.collapseDelay, range: 0...2, step: 0.05) { String(format: "%.2fs", $0) }
            ToggleRow(title: "Haptic feedback", subtitle: "A light tick on the trackpad when the notch opens.", isOn: $settings.hapticFeedback)
        }
        SettingsCard(title: "Where it shows") {
            MenuRow(title: "Display", selection: $settings.display, options: DisplayChoice.allCases) { $0.label }
            MenuRow(title: "In full screen apps",
                    subtitle: "Hovering at the top of a full screen app would cover its toolbar.",
                    selection: $settings.fullScreenBehavior, options: FullScreenBehavior.allCases) { $0.label }
            ToggleRow(title: "Keep visible when music is paused", isOn: $settings.keepVisibleWhenPaused)
        }
    }
}

// MARK: - Appearance

private struct AppearancePage: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NOTCH STYLE").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).padding(.leading, 4)
            ChoiceTiles(selection: $settings.collapsedStyle, options: CollapsedStyle.allCases,
                        title: { $0.label }, detail: { $0.detail }) { style in
                StyleArt(style: style)
            }
        }
        if settings.collapsedStyle.isSlim {
            SettingsCard {
                SliderRow(title: "\(settings.collapsedStyle.label) intensity",
                          value: $settings.electricIntensity, range: 0.2...1.5, format: pct)
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            Text("PANEL").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).padding(.leading, 4)
            ChoiceTiles(selection: $settings.surfaceStyle, options: SurfaceStyle.allCases,
                        title: { $0.label },
                        detail: { $0 == .solid ? "Pure black, one with the hardware notch." : "Glass below the notch; the notch itself stays black." }) { style in
                SurfaceArt(style: style)
            }
        }
        SettingsCard {
            Row(title: "Size") {
                Picker("", selection: $settings.cardSize) {
                    ForEach(CardSize.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 230)
            }
            SliderRow(title: "Corner radius", value: $settings.cornerRadius, range: 12...40, step: 1) { "\(Int($0)) pt" }
        }
        SettingsCard(title: "Color") {
            MenuRow(title: "Accent color", selection: $settings.accentSource, options: AccentSource.allCases) { $0.label }
            if settings.accentSource == .custom {
                Row(title: "Custom color") {
                    ColorPicker("", selection: $settings.customAccent, supportsOpacity: false).labelsHidden()
                }
            }
        }
        SettingsCard(title: "Details") {
            ToggleRow(title: "Show artwork in the notch", isOn: $settings.showArtworkInNotch)
            ToggleRow(title: "Pulse artwork with the beat", isOn: $settings.artworkPulse)
            ToggleRow(title: "Scroll long song titles", subtitle: "Titles that don't fit glide across and back instead of being cut off.",
                      isOn: $settings.scrollingTitles)
        }
    }
}

private struct StyleArt: View {
    let style: CollapsedStyle
    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
            switch style {
            case .wings:
                HStack(spacing: 0) {
                    RoundedRectangle(cornerRadius: 3).fill(LinearGradient(colors: [.orange, .pink], startPoint: .top, endPoint: .bottom))
                        .frame(width: 14, height: 14).padding(.leading, 6)
                    Spacer()
                    HStack(spacing: 2) {
                        ForEach([8.0, 13, 6, 11], id: \.self) { h in Capsule().fill(.white.opacity(0.85)).frame(width: 2.5, height: h) }
                    }
                    .padding(.trailing, 7)
                }
                .frame(width: 120, height: 22)
                .background(UnevenRoundedRectangle(bottomLeadingRadius: 7, bottomTrailingRadius: 7).fill(.black))
                .shadow(color: .pink.opacity(0.6), radius: 6, y: 2)
            case .electric:
                ZStack {
                    UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8)
                        .stroke(Color.cyan, lineWidth: 3).blur(radius: 4)
                    UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8).fill(.black)
                    PlasmaGlyph().stroke(Color(red: 0.6, green: 0.95, blue: 1), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
                        .shadow(color: .cyan, radius: 3)
                    Circle().fill(.white).frame(width: 5, height: 5).shadow(color: .white, radius: 4)
                        .offset(x: -26, y: 11)
                }
                .frame(width: 84, height: 22)
            case .liquid:
                ZStack(alignment: .top) {
                    Capsule().fill(LinearGradient(colors: [.purple, .pink], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 90, height: 20).blur(radius: 9).offset(y: 14).opacity(0.7)
                    UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8).fill(.black).frame(width: 84, height: 22)
                    ForEach(Array([(-24.0, 8.0, 5.0), (-4.0, 15.0, 6.0), (16.0, 5.0, 4.5), (30.0, 11.0, 4.0)].enumerated()), id: \.offset) { _, d in
                        Circle().fill(.black).frame(width: d.2 * 2, height: d.2 * 2).offset(x: d.0, y: 22 + d.1 - d.2)
                    }
                }
                .frame(width: 100, height: 46, alignment: .top)
            case .leak:
                ZStack {
                    UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8).fill(.black)
                    LeakGlyph().stroke(ElectricLeak.blue, style: StrokeStyle(lineWidth: 3, lineJoin: .miter)).blur(radius: 3)
                    LeakGlyph().stroke(ElectricLeak.ice, style: StrokeStyle(lineWidth: 1, lineJoin: .miter))
                }
                .frame(width: 84, height: 22)
            case .smoke:
                ZStack(alignment: .top) {
                    ForEach(Array([(-30.0, 22.0, 16.0, Color.purple), (-8.0, 30.0, 20.0, Color.pink),
                                   (18.0, 26.0, 18.0, Color.cyan), (36.0, 18.0, 13.0, Color.purple)].enumerated()), id: \.offset) { _, p in
                        Ellipse().fill(p.3.opacity(0.55)).frame(width: p.2 * 2, height: p.2 * 1.4)
                            .offset(x: p.0, y: p.1).blur(radius: 7)
                    }
                    UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8).fill(.black).frame(width: 84, height: 22)
                }
                .frame(width: 110, height: 60, alignment: .top)
            }
        }
    }
}

/// A few jagged arcs on the notch edge (for the Electric Leak tile).
private struct LeakGlyph: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let arcs: [[CGPoint]] = [
            [CGPoint(x: -1, y: 6), CGPoint(x: -4, y: 9), CGPoint(x: 0, y: 12), CGPoint(x: -3, y: 16), CGPoint(x: 2, y: 22),
             CGPoint(x: 7, y: 21), CGPoint(x: 10, y: 25), CGPoint(x: 16, y: 22.5)],
            [CGPoint(x: 34, y: 22.5), CGPoint(x: 39, y: 26), CGPoint(x: 43, y: 21.5), CGPoint(x: 48, y: 25.5), CGPoint(x: 54, y: 22)],
            [CGPoint(x: 46, y: 24), CGPoint(x: 47, y: 30), CGPoint(x: 44, y: 33)],
            [CGPoint(x: 70, y: 23), CGPoint(x: 76, y: 26), CGPoint(x: 80, y: 21), CGPoint(x: 86, y: 20), CGPoint(x: 84, y: 14),
             CGPoint(x: 88, y: 10), CGPoint(x: 85, y: 5)],
        ]
        for a in arcs { p.addLines(a.map { CGPoint(x: r.minX + $0.x, y: r.minY + $0.y) }) }
        return p
    }
}

private struct PlasmaGlyph: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let pts: [CGPoint] = [
            CGPoint(x: 0, y: 2), CGPoint(x: -1.5, y: 7), CGPoint(x: 1, y: 12), CGPoint(x: 2, y: 18), CGPoint(x: 9, y: 23.5),
            CGPoint(x: 20, y: 21.5), CGPoint(x: 32, y: 23.5), CGPoint(x: 44, y: 21), CGPoint(x: 56, y: 24), CGPoint(x: 68, y: 21.5),
            CGPoint(x: 76, y: 23), CGPoint(x: 83, y: 17), CGPoint(x: 85.5, y: 11), CGPoint(x: 83, y: 6), CGPoint(x: 84, y: 2),
        ]
        p.move(to: pts[0])
        pts.dropFirst().forEach { p.addLine(to: $0) }
        return p
    }
}

private struct SurfaceArt: View {
    let style: SurfaceStyle
    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
            UnevenRoundedRectangle(bottomLeadingRadius: 12, bottomTrailingRadius: 12)
                .fill(style == .solid ? AnyShapeStyle(Color.black)
                                      : AnyShapeStyle(LinearGradient(colors: [.black, .white.opacity(0.22)], startPoint: .top, endPoint: .bottom)))
                .overlay(UnevenRoundedRectangle(bottomLeadingRadius: 12, bottomTrailingRadius: 12).strokeBorder(.white.opacity(style == .glass ? 0.25 : 0)))
                .frame(width: 110, height: 58)
        }
    }
}

// MARK: - Glow

private struct GlowPage: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        SettingsCard {
            ToggleRow(title: "Neon glow", subtitle: "Takes its colors from the album art.", isOn: $settings.neonEnabled)
        }
        Group {
            SettingsCard(title: "Look") {
                SliderRow(title: "Intensity", value: $settings.neonIntensity, range: 0.1...1.5, format: pct)
                SliderRow(title: "Spread", value: $settings.neonSpread, range: 0.3...2.5) { String(format: "%.1f×", $0) }
                ToggleRow(title: "Bright rim line", isOn: $settings.neonRim)
            }
            SettingsCard(title: "Motion") {
                MenuRow(title: "Pulse with", selection: $settings.neonDriver, options: GlowDriver.allCases) { $0.label }
                ToggleRow(title: "Flowing colors", isOn: $settings.neonFlow)
                if settings.neonFlow {
                    SliderRow(title: "Flow speed", value: $settings.neonFlowSpeed, range: 0.05...2) { String(format: "%.2f×", $0) }
                }
            }
        }
        .disabled(!settings.neonEnabled)
        .opacity(settings.neonEnabled ? 1 : 0.5)
    }
}

// MARK: - Visualizer

private struct VisualizerPage: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("STYLE").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).padding(.leading, 4)
            ChoiceTiles(selection: $settings.visualizerStyle, options: VisualizerStyle.allCases,
                        title: { $0.label }, detail: { _ in "" }) { style in
                VisualizerArt(style: style)
            }
        }
        SettingsCard(title: "Bars") {
            Row(title: "Bars in the open panel") {
                Picker("", selection: $settings.barCount) {
                    ForEach([16, 24, 32, 48, 64], id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 230)
            }
            ToggleRow(title: "Show visualizer in the notch", isOn: $settings.showVisualizerInNotch)
            if settings.showVisualizerInNotch {
                Row(title: "Bars in the notch") {
                    Stepper("\(settings.notchBarCount)", value: $settings.notchBarCount, in: 3...9).monospacedDigit()
                }
            }
        }
        SettingsCard(title: "Response") {
            SliderRow(title: "Sensitivity", value: $settings.sensitivity, range: -12...12, step: 1) { String(format: "%+.0f dB", $0) }
            SliderRow(title: "Smoothing", value: $settings.smoothing, range: 0...1, format: pct)
            SliderRow(title: "Contrast", value: $settings.contrast, range: 1...3.5) { String(format: "%.1f", $0) }
        }
    }
}

private struct VisualizerArt: View {
    let style: VisualizerStyle
    private let values: [CGFloat] = [0.35, 0.7, 0.95, 0.6, 0.8, 0.45, 0.65, 0.3]
    var body: some View {
        HStack(alignment: style == .bottom ? .bottom : .center, spacing: 4) {
            ForEach(values.indices, id: \.self) { i in
                let v = values[i]
                if style == .dots {
                    VStack(spacing: 2.5) {
                        ForEach(0..<6, id: \.self) { k in
                            Circle().fill(.white.opacity(5 - k < Int(v * 6) ? 0.9 : 0.15)).frame(width: 5, height: 5)
                        }
                    }
                } else {
                    Capsule().fill(LinearGradient(colors: [.pink, .purple], startPoint: .top, endPoint: .bottom))
                        .frame(width: 6, height: 46 * v)
                }
            }
        }
        .frame(height: 50)
    }
}

// MARK: - Playback

private struct PlaybackPage: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        SettingsCard(title: "Source") {
            MenuRow(title: "Preferred player",
                    subtitle: "Spotify and Apple Music are fully supported. Other apps still drive the visualizer.",
                    selection: $settings.preferredPlayer, options: PreferredPlayer.allCases) { $0.label }
        }
        SettingsCard(title: "Details") {
            ToggleRow(title: "Show artist", isOn: $settings.showArtist)
            ToggleRow(title: "Show source app icon", isOn: $settings.showSourceIcon)
            ToggleRow(title: "Scroll long song titles", isOn: $settings.scrollingTitles)
        }
    }
}

// MARK: - Meeting

private struct MeetingPage: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var meeting = AppServices.shared.meeting

    var body: some View {
        SettingsCard {
            ToggleRow(title: "Meeting mode",
                      subtitle: "When an app uses your microphone, the notch switches to a call view: your call app, a live voice visualizer and a mic mute button, instead of a song that isn't playing.",
                      isOn: $settings.meetingMode)
            Row(title: "Status") {
                HStack(spacing: 6) {
                    Circle().fill(meeting.isActive ? Color.green : Color.secondary.opacity(0.5)).frame(width: 8, height: 8)
                    Text(meeting.isActive ? "On a call · \(meeting.displayName)" : "No call right now")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
        }
        Group {
            SettingsCard(title: "Music") {
                ToggleRow(title: "Pause music when a call starts", isOn: $settings.pauseMusicOnCall)
                ToggleRow(title: "Resume music after the call", isOn: $settings.resumeMusicAfterCall)
                    .disabled(!settings.pauseMusicOnCall)
            }
            SettingsCard(title: "Display") {
                ToggleRow(title: "Show call timer", isOn: $settings.showCallTimer)
            }
        }
        .disabled(!settings.meetingMode)
        .opacity(settings.meetingMode ? 1 : 0.5)
        Text("Works with Google Meet (any browser), Zoom, Discord, Teams, FaceTime, Slack, WhatsApp, Webex and more. The mute button mutes your Mac's microphone for every app.")
            .font(.system(size: 11)).foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }
}

// MARK: - Gestures

private struct GesturesPage: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var taps: TapDetector
    @State private var lit: TapDetector.Side?
    @State private var litID = UUID()
    @State private var lastDouble: TapDetector.Side?
    @State private var calibrating = false
    @State private var calibrated = TapCalibration.load().calibrated
    @State private var lastTapCount = 0

    var body: some View {
        SettingsCard {
            ToggleRow(title: "Tap gestures",
                      subtitle: "Double tap the case to the right of the trackpad for the next song, to the left for the previous one.",
                      isOn: $settings.tapGestures)
        }

        VStack(spacing: 14) {
            LaptopBase(lit: lit, litID: litID)
                .frame(height: 170)
            Group {
                if !taps.available {
                    Label("Motion sensors aren't available on this Mac.", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                } else if calibrating {
                    Label("Now tap firmly on the RIGHT of the trackpad…", systemImage: "hand.tap.fill")
                        .foregroundStyle(Color.accentColor)
                } else if let d = lastDouble {
                    Label(d == .right ? "Double tap right → Next song" : "Double tap left → Previous song",
                          systemImage: d == .right ? "forward.fill" : "backward.fill")
                        .foregroundStyle(.green)
                } else {
                    Text("Try it: tap beside the trackpad and watch the pads light up.")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.system(size: 12, weight: .medium))
            .frame(height: 16)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.045)))

        SettingsCard(title: "Tuning") {
            SliderRow(title: "Sensitivity", value: $settings.tapSensitivity, range: 0...1, format: pct)
            Row(title: "Calibrate sides",
                subtitle: calibrated ? "Calibrated for this Mac." : "Teaches betterNotch which side is which on your Mac. Recommended.") {
                HStack {
                    if calibrated {
                        Button("Reset") { taps.resetCalibration(); calibrated = false }
                    }
                    Button(calibrating ? "Cancel" : "Calibrate") { calibrating.toggle() }
                        .buttonStyle(.borderedProminent)
                }
            }
            ToggleRow(title: "Swap left and right", isOn: $settings.tapSwapSides)
        }

        Text("Uses your MacBook's built-in motion sensor. Nothing leaves your Mac. Very light taps may be ignored on purpose, so typing doesn't skip songs.")
            .font(.system(size: 11)).foregroundStyle(.secondary).padding(.horizontal, 4)
            .onAppear(perform: startTesting)
            .onDisappear(perform: stopTesting)
    }

    private func startTesting() {
        taps.sensitivity = Float(settings.tapSensitivity)
        taps.start()
        taps.onTap = { side, _ in
            if calibrating {
                taps.calibrateRight()
                calibrating = false
                calibrated = true
                flash(.right)
                return
            }
            flash(settings.tapSwapSides ? (side == .left ? .right : .left) : side)
        }
        let original = taps.onDoubleTap
        taps.onDoubleTap = { side in
            original?(side)
            let s = settings.tapSwapSides ? (side == .left ? TapDetector.Side.right : .left) : side
            withAnimation { lastDouble = s }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { if lastDouble == s { withAnimation { lastDouble = nil } } }
        }
        testDoubleHandler = original
    }

    private func stopTesting() {
        taps.onTap = nil
        if let h = testDoubleHandler { taps.onDoubleTap = h }
        if !settings.tapGestures { taps.stop() }
    }

    private func flash(_ side: TapDetector.Side) {
        litID = UUID()
        withAnimation(.easeOut(duration: 0.1)) { lit = side }
        let id = litID
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            if litID == id { withAnimation(.easeIn(duration: 0.35)) { lit = nil } }
        }
    }
}

/// Keeps the app's own double-tap handler while the Settings test page wraps it.
private var testDoubleHandler: ((TapDetector.Side) -> Void)?

private struct LaptopBase: View {
    let lit: TapDetector.Side?
    let litID: UUID

    var body: some View {
        GeometryReader { geo in
            let w = min(geo.size.width, 420)
            ZStack {
                // keyboard deck
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(LinearGradient(colors: [Color(white: 0.32), Color(white: 0.22)], startPoint: .top, endPoint: .bottom))
                    .frame(width: w, height: geo.size.height)
                VStack(spacing: 10) {
                    // keys
                    VStack(spacing: 4) {
                        ForEach(0..<4, id: \.self) { _ in
                            HStack(spacing: 4) {
                                ForEach(0..<12, id: \.self) { _ in
                                    RoundedRectangle(cornerRadius: 2).fill(Color(white: 0.12)).frame(height: 11)
                                }
                            }
                        }
                    }
                    .frame(width: w - 60)
                    HStack(spacing: 10) {
                        pad(.left, width: (w - 60 - 150) / 2 - 10)
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color(white: 0.27))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.white.opacity(0.08)))
                            .frame(width: 150, height: 80)
                        pad(.right, width: (w - 60 - 150) / 2 - 10)
                    }
                }
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func pad(_ side: TapDetector.Side, width: CGFloat) -> some View {
        let on = lit == side
        return ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                .foregroundStyle(on ? Color.orange : .white.opacity(0.25))
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? Color.orange.opacity(0.35) : .clear))
            VStack(spacing: 3) {
                Image(systemName: side == .right ? "forward.fill" : "backward.fill")
                    .font(.system(size: 15, weight: .bold))
                Text(side == .right ? "Next" : "Previous").font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(on ? .white : .white.opacity(0.5))
        }
        .frame(width: max(40, width), height: 80)
        .scaleEffect(on ? 1.06 : 1)
        .shadow(color: on ? .orange.opacity(0.8) : .clear, radius: 12)
    }
}

// MARK: - Advanced

private struct AdvancedPage: View {
    @ObservedObject var settings: AppSettings
    @State private var confirmReset = false

    var body: some View {
        SettingsCard(title: "Notch fit") {
            SliderRow(title: "Height adjust", value: $settings.heightAdjust, range: -6...6, step: 0.5) { String(format: "%+.1f pt", $0) }
            SliderRow(title: "Width adjust", value: $settings.widthAdjust, range: -10...30, step: 1) { String(format: "%+.0f pt", $0) }
        }
        Text("Nudge these if the hardware notch peeks out around the edges.")
            .font(.system(size: 11)).foregroundStyle(.secondary).padding(.horizontal, 4)
        SettingsCard(title: "Maintenance") {
            Row(title: "Log file", subtitle: "~/Library/Logs/betterNotch.log") {
                Button("Open") {
                    NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser
                        .appendingPathComponent("Library/Logs/betterNotch.log"))
                }
            }
            Row(title: "Reset everything", subtitle: "Every setting on every page goes back to its default.") {
                Button("Reset All…", role: .destructive) { confirmReset = true }
            }
        }
        .confirmationDialog("Reset all settings to their defaults?", isPresented: $confirmReset) {
            Button("Reset All", role: .destructive) { settings.resetToDefaults() }
        }
    }
}

// MARK: - About

private struct AboutPage: View {
    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 128, height: 128)
                .shadow(color: .purple.opacity(0.5), radius: 24)
            Text("betterNotch").font(.system(size: 30, weight: .bold, design: .rounded))
            Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–")")
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button {
                    NSWorkspace.shared.open(URL(string: "https://github.com/tegemenozyurek/betterNotch")!)
                } label: { Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right") }
                Button {
                    NSWorkspace.shared.open(URL(string: "https://github.com/tegemenozyurek/betterNotch/issues")!)
                } label: { Label("Report an issue", systemImage: "ladybug") }
            }
            .controlSize(.large)
            Button("Quit betterNotch") { NSApp.terminate(nil) }
                .buttonStyle(.link)
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 20)
    }
}
