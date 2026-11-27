import AppKit
import SwiftUI

final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let host = NSHostingController(rootView: SettingsView(settings: .shared))
            let w = NSWindow(contentViewController: host)
            w.title = "betterNotch Settings"
            w.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
            w.isReleasedWhenClosed = false
            w.setContentSize(NSSize(width: 560, height: 600))
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        TabView {
            GeneralTab(settings: settings)
                .tabItem { Label("General", systemImage: "gearshape") }
            AppearanceTab(settings: settings)
                .tabItem { Label("Appearance", systemImage: "paintpalette") }
            GlowTab(settings: settings)
                .tabItem { Label("Neon Glow", systemImage: "light.max") }
            VisualizerTab(settings: settings)
                .tabItem { Label("Visualizer", systemImage: "waveform") }
            PlaybackTab(settings: settings)
                .tabItem { Label("Playback", systemImage: "play.circle") }
            AdvancedTab(settings: settings)
                .tabItem { Label("Advanced", systemImage: "slider.horizontal.3") }
            AboutTab()
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(minWidth: 560, minHeight: 600)
    }
}

// MARK: - Tabs

private struct GeneralTab: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Section("Startup") {
                Toggle("Launch at login", isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.launchAtLogin = $0 }))
                Toggle("Show menu bar icon", isOn: $settings.showMenuBarIcon)
                if !settings.showMenuBarIcon {
                    Text("Open betterNotch again from your Desktop to get back to Settings.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Interaction") {
                Picker("Open the notch on", selection: $settings.expandTrigger) {
                    ForEach(ExpandTrigger.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                if settings.expandTrigger == .hover {
                    LabeledSlider(title: "Hover delay", value: $settings.hoverDelay, range: 0...1, step: 0.05, format: "%.2f s")
                }
                LabeledSlider(title: "Close delay", value: $settings.collapseDelay, range: 0...2, step: 0.05, format: "%.2f s")
                Toggle("Haptic feedback on open", isOn: $settings.hapticFeedback)
            }
            Section("Display") {
                Picker("Show on", selection: $settings.display) {
                    ForEach(DisplayChoice.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Keep visible when music is paused", isOn: $settings.keepVisibleWhenPaused)
            }
            RestoreDefaultsRow(settings: settings, section: .general)
        }
        .formStyle(.grouped)
    }
}

private struct AppearanceTab: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Section("Panel") {
                Picker("Background", selection: $settings.surfaceStyle) {
                    ForEach(SurfaceStyle.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                Text(settings.surfaceStyle == .solid
                     ? "Pure black, blends perfectly with the hardware notch."
                     : "Glass below the notch; the notch area itself stays black.")
                    .font(.caption).foregroundStyle(.secondary)
                Picker("Size", selection: $settings.cardSize) {
                    ForEach(CardSize.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                LabeledSlider(title: "Corner radius", value: $settings.cornerRadius, range: 12...40, step: 1, format: "%.0f pt")
            }
            Section("Color") {
                Picker("Accent color", selection: $settings.accentSource) {
                    ForEach(AccentSource.allCases) { Text($0.label).tag($0) }
                }
                if settings.accentSource == .custom {
                    ColorPicker("Custom color", selection: $settings.customAccent, supportsOpacity: false)
                }
            }
            Section("Album artwork") {
                Toggle("Show artwork in the notch", isOn: $settings.showArtworkInNotch)
                Toggle("Pulse artwork with the beat", isOn: $settings.artworkPulse)
            }
            RestoreDefaultsRow(settings: settings, section: .appearance)
        }
        .formStyle(.grouped)
    }
}

private struct GlowTab: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Section {
                Toggle("Neon glow", isOn: $settings.neonEnabled)
            } footer: {
                Text("A light that hugs the notch's edge and reacts to your music.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Group {
                Section("Look") {
                    LabeledSlider(title: "Intensity", value: $settings.neonIntensity, range: 0.1...1.5, step: 0.05, format: "%.0f%%", scale: 100)
                    LabeledSlider(title: "Spread", value: $settings.neonSpread, range: 0.3...2.5, step: 0.05, format: "%.1fx")
                    Toggle("Bright rim line", isOn: $settings.neonRim)
                }
                Section("Motion") {
                    Picker("Pulse with", selection: $settings.neonDriver) {
                        ForEach(GlowDriver.allCases) { Text($0.label).tag($0) }
                    }
                    Toggle("Flowing colors", isOn: $settings.neonFlow)
                    if settings.neonFlow {
                        LabeledSlider(title: "Flow speed", value: $settings.neonFlowSpeed, range: 0.05...2, step: 0.05, format: "%.2fx")
                    }
                }
            }
            .disabled(!settings.neonEnabled)
            RestoreDefaultsRow(settings: settings, section: .glow)
        }
        .formStyle(.grouped)
    }
}

private struct VisualizerTab: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Section("Style") {
                Picker("Style", selection: $settings.visualizerStyle) {
                    ForEach(VisualizerStyle.allCases) { Text($0.label).tag($0) }
                }
                Picker("Bars in panel", selection: $settings.barCount) {
                    ForEach([16, 24, 32, 48, 64], id: \.self) { Text("\($0)").tag($0) }
                }
                Toggle("Show visualizer in the notch", isOn: $settings.showVisualizerInNotch)
                if settings.showVisualizerInNotch {
                    Stepper("Bars in notch: \(settings.notchBarCount)", value: $settings.notchBarCount, in: 3...9)
                }
            }
            Section("Response") {
                LabeledSlider(title: "Sensitivity", value: $settings.sensitivity, range: -12...12, step: 1, format: "%+.0f dB")
                LabeledSlider(title: "Smoothing", value: $settings.smoothing, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                LabeledSlider(title: "Contrast", value: $settings.contrast, range: 1...3.5, step: 0.1, format: "%.1f")
            }
            RestoreDefaultsRow(settings: settings, section: .visualizer)
        }
        .formStyle(.grouped)
    }
}

private struct PlaybackTab: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Section("Source") {
                Picker("Preferred player", selection: $settings.preferredPlayer) {
                    ForEach(PreferredPlayer.allCases) { Text($0.label).tag($0) }
                }
                Text("Spotify and Apple Music are fully supported. Other apps still drive the visualizer.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Details") {
                Toggle("Show artist", isOn: $settings.showArtist)
                Toggle("Show source app icon", isOn: $settings.showSourceIcon)
            }
            RestoreDefaultsRow(settings: settings, section: .playback)
        }
        .formStyle(.grouped)
    }
}

private struct AdvancedTab: View {
    @ObservedObject var settings: AppSettings
    @State private var confirmReset = false

    var body: some View {
        Form {
            Section {
                LabeledSlider(title: "Height adjust", value: $settings.heightAdjust, range: -6...6, step: 0.5, format: "%+.1f pt")
                LabeledSlider(title: "Width adjust", value: $settings.widthAdjust, range: -10...30, step: 1, format: "%+.0f pt")
            } header: {
                Text("Notch fit")
            } footer: {
                Text("Fine-tune if the hardware notch peeks out around the edges.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Maintenance") {
                Button("Open log file") {
                    let url = FileManager.default.homeDirectoryForCurrentUser
                        .appendingPathComponent("Library/Logs/betterNotch.log")
                    NSWorkspace.shared.open(url)
                }
                Button("Reset all settings…", role: .destructive) { confirmReset = true }
            }
            RestoreDefaultsRow(settings: settings, section: .advanced)
        }
        .formStyle(.grouped)
        .confirmationDialog("Reset all settings to their defaults?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) { settings.resetToDefaults() }
        }
    }
}

private struct AboutTab: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 112, height: 112)
            Text("betterNotch")
                .font(.system(size: 26, weight: .bold, design: .rounded))
            Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–")")
                .foregroundStyle(.secondary)
            Text("Your notch, now listening to your music.")
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer().frame(height: 8)
            Button("Quit betterNotch") { NSApp.terminate(nil) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Components

private struct RestoreDefaultsRow: View {
    @ObservedObject var settings: AppSettings
    let section: AppSettings.Section

    var body: some View {
        Section {
            HStack {
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) { settings.restore(section) }
                } label: {
                    Label("Restore Defaults", systemImage: "arrow.counterclockwise")
                }
            }
        }
    }
}

private struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: String
    var scale: Double = 1

    var body: some View {
        HStack {
            Text(title)
            Slider(value: $value, in: range, step: step)
            Text(String(format: format, value * scale))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 64, alignment: .trailing)
        }
    }
}
