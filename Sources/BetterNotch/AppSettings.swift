import AppKit
import ServiceManagement
import SwiftUI

// MARK: - Options

enum ExpandTrigger: String, CaseIterable, Identifiable {
    case hover, click
    var id: Self { self }
    var label: String { self == .hover ? "Hover" : "Click" }
}

enum DisplayChoice: String, CaseIterable, Identifiable {
    case notch, main
    var id: Self { self }
    var label: String { self == .notch ? "Built-in display (with notch)" : "Main display" }
}

enum SurfaceStyle: String, CaseIterable, Identifiable {
    case solid, glass
    var id: Self { self }
    var label: String { self == .solid ? "Solid black" : "Liquid Glass" }
}

enum CardSize: String, CaseIterable, Identifiable {
    case compact, regular, large
    var id: Self { self }
    var label: String { rawValue.capitalized }
    var width: CGFloat {
        switch self {
        case .compact: return 330
        case .regular: return 375
        case .large: return 430
        }
    }
}

enum AccentSource: String, CaseIterable, Identifiable {
    case artwork, custom, rainbow
    var id: Self { self }
    var label: String {
        switch self {
        case .artwork: return "From album artwork"
        case .custom: return "Custom color"
        case .rainbow: return "Rainbow"
        }
    }
}

enum GlowDriver: String, CaseIterable, Identifiable {
    case bass, level, steady
    var id: Self { self }
    var label: String {
        switch self {
        case .bass: return "Bass"
        case .level: return "Overall loudness"
        case .steady: return "Steady (no pulse)"
        }
    }
}

enum VisualizerStyle: String, CaseIterable, Identifiable {
    case centered, bottom, dots
    var id: Self { self }
    var label: String {
        switch self {
        case .centered: return "Centered bars"
        case .bottom: return "Rising bars"
        case .dots: return "LED dots"
        }
    }
}

enum PreferredPlayer: String, CaseIterable, Identifiable {
    case auto, spotify, music
    var id: Self { self }
    var label: String {
        switch self {
        case .auto: return "Automatic (whichever is playing)"
        case .spotify: return "Spotify"
        case .music: return "Apple Music"
        }
    }
}

enum CollapsedStyle: String, CaseIterable, Identifiable {
    case wings, electric, leak, liquid, smoke
    var id: Self { self }
    var label: String {
        switch self {
        case .wings: return "Wings"
        case .electric: return "Electric"
        case .liquid: return "Liquid"
        case .smoke: return "Smoke"
        case .leak: return "Electric Leak"
        }
    }
    var detail: String {
        switch self {
        case .wings: return "Album art and a mini visualizer on both sides."
        case .electric: return "The notch's edge comes alive with plasma, racing currents and sparks."
        case .liquid: return "Black liquid drips from the notch with the bass and flows back in."
        case .smoke: return "Soft, colored smoke curls out from under the notch and swells with the music."
        case .leak: return "Jagged blue-white arcs leak around the notch like a faulty wire and discharge on the beat."
        }
    }
    /// Slim styles draw their effect around a narrow notch instead of showing content.
    var isSlim: Bool { self != .wings }
}

enum FullScreenBehavior: String, CaseIterable, Identifiable {
    case clickOnly, hide, normal
    var id: Self { self }
    var label: String {
        switch self {
        case .clickOnly: return "Open on click only"
        case .hide: return "Hide"
        case .normal: return "Same as desktop"
        }
    }
}

// MARK: - Store

/// All user settings, persisted in UserDefaults.
final class AppSettings: ObservableObject {
    static let shared = AppSettings()
    private let d = UserDefaults.standard

    // General
    @Published var expandTrigger: ExpandTrigger { didSet { d.set(expandTrigger.rawValue, forKey: "expandTrigger") } }
    @Published var hoverDelay: Double { didSet { d.set(hoverDelay, forKey: "hoverDelay") } }
    @Published var collapseDelay: Double { didSet { d.set(collapseDelay, forKey: "collapseDelay") } }
    @Published var hapticFeedback: Bool { didSet { d.set(hapticFeedback, forKey: "hapticFeedback") } }
    @Published var showMenuBarIcon: Bool { didSet { d.set(showMenuBarIcon, forKey: "showMenuBarIcon") } }
    @Published var display: DisplayChoice { didSet { d.set(display.rawValue, forKey: "display") } }
    @Published var keepVisibleWhenPaused: Bool { didSet { d.set(keepVisibleWhenPaused, forKey: "keepVisibleWhenPaused") } }
    @Published var fullScreenBehavior: FullScreenBehavior { didSet { d.set(fullScreenBehavior.rawValue, forKey: "fullScreenBehavior") } }

    // Appearance
    @Published var surfaceStyle: SurfaceStyle { didSet { d.set(surfaceStyle.rawValue, forKey: "surfaceStyle") } }
    @Published var cardSize: CardSize { didSet { d.set(cardSize.rawValue, forKey: "cardSize") } }
    @Published var cornerRadius: Double { didSet { d.set(cornerRadius, forKey: "cornerRadius") } }
    @Published var accentSource: AccentSource { didSet { d.set(accentSource.rawValue, forKey: "accentSource") } }
    @Published var customAccent: Color { didSet { d.set(customAccent.hexString, forKey: "customAccent") } }
    @Published var showArtworkInNotch: Bool { didSet { d.set(showArtworkInNotch, forKey: "showArtworkInNotch") } }
    @Published var artworkPulse: Bool { didSet { d.set(artworkPulse, forKey: "artworkPulse") } }
    @Published var collapsedStyle: CollapsedStyle { didSet { d.set(collapsedStyle.rawValue, forKey: "collapsedStyle") } }
    @Published var electricIntensity: Double { didSet { d.set(electricIntensity, forKey: "electricIntensity") } }
    @Published var scrollingTitles: Bool { didSet { d.set(scrollingTitles, forKey: "scrollingTitles") } }

    // Neon glow
    @Published var neonEnabled: Bool { didSet { d.set(neonEnabled, forKey: "neonEnabled") } }
    @Published var neonIntensity: Double { didSet { d.set(neonIntensity, forKey: "neonIntensity") } }
    @Published var neonSpread: Double { didSet { d.set(neonSpread, forKey: "neonSpread") } }
    @Published var neonDriver: GlowDriver { didSet { d.set(neonDriver.rawValue, forKey: "neonDriver") } }
    @Published var neonFlow: Bool { didSet { d.set(neonFlow, forKey: "neonFlow") } }
    @Published var neonFlowSpeed: Double { didSet { d.set(neonFlowSpeed, forKey: "neonFlowSpeed") } }
    @Published var neonRim: Bool { didSet { d.set(neonRim, forKey: "neonRim") } }

    // Visualizer
    @Published var visualizerStyle: VisualizerStyle { didSet { d.set(visualizerStyle.rawValue, forKey: "visualizerStyle") } }
    @Published var barCount: Int { didSet { d.set(barCount, forKey: "barCount") } }
    @Published var notchBarCount: Int { didSet { d.set(notchBarCount, forKey: "notchBarCount") } }
    @Published var showVisualizerInNotch: Bool { didSet { d.set(showVisualizerInNotch, forKey: "showVisualizerInNotch") } }
    @Published var sensitivity: Double { didSet { d.set(sensitivity, forKey: "sensitivity") } }
    @Published var smoothing: Double { didSet { d.set(smoothing, forKey: "smoothing") } }
    @Published var contrast: Double { didSet { d.set(contrast, forKey: "contrast") } }

    // Playback
    @Published var preferredPlayer: PreferredPlayer { didSet { d.set(preferredPlayer.rawValue, forKey: "preferredPlayer") } }
    @Published var showSourceIcon: Bool { didSet { d.set(showSourceIcon, forKey: "showSourceIcon") } }
    @Published var showArtist: Bool { didSet { d.set(showArtist, forKey: "showArtist") } }

    // Meeting mode
    @Published var meetingMode: Bool { didSet { d.set(meetingMode, forKey: "meetingMode") } }
    @Published var pauseMusicOnCall: Bool { didSet { d.set(pauseMusicOnCall, forKey: "pauseMusicOnCall") } }
    @Published var resumeMusicAfterCall: Bool { didSet { d.set(resumeMusicAfterCall, forKey: "resumeMusicAfterCall") } }
    @Published var showCallTimer: Bool { didSet { d.set(showCallTimer, forKey: "showCallTimer") } }

    // Gestures
    @Published var tapGestures: Bool { didSet { d.set(tapGestures, forKey: "tapGestures") } }
    @Published var tapSensitivity: Double { didSet { d.set(tapSensitivity, forKey: "tapSensitivity") } }
    @Published var tapSwapSides: Bool { didSet { d.set(tapSwapSides, forKey: "tapSwapSides") } }

    // Advanced
    @Published var heightAdjust: Double { didSet { d.set(heightAdjust, forKey: "heightAdjust") } }
    @Published var widthAdjust: Double { didSet { d.set(widthAdjust, forKey: "widthAdjust") } }

    /// Factory defaults, in one place.
    enum Default {
        static let expandTrigger = ExpandTrigger.hover
        static let hoverDelay = 0.05
        static let collapseDelay = 0.3
        static let hapticFeedback = true
        static let showMenuBarIcon = true
        static let display = DisplayChoice.notch
        static let keepVisibleWhenPaused = true
        static let fullScreenBehavior = FullScreenBehavior.clickOnly

        static let surfaceStyle = SurfaceStyle.solid
        static let cardSize = CardSize.regular
        static let cornerRadius = 26.0
        static let accentSource = AccentSource.artwork
        static let customAccent = Color(red: 1, green: 0.27, blue: 0.55)
        static let showArtworkInNotch = true
        static let artworkPulse = true
        static let collapsedStyle = CollapsedStyle.wings
        static let electricIntensity = 0.8
        static let scrollingTitles = true

        static let meetingMode = true
        static let pauseMusicOnCall = true
        static let resumeMusicAfterCall = true
        static let showCallTimer = true

        static let tapGestures = false
        static let tapSensitivity = 0.4
        static let tapSwapSides = false

        static let neonEnabled = true
        static let neonIntensity = 0.85
        static let neonSpread = 1.0
        static let neonDriver = GlowDriver.bass
        static let neonFlow = true
        static let neonFlowSpeed = 0.5
        static let neonRim = true

        static let visualizerStyle = VisualizerStyle.centered
        static let barCount = 32
        static let notchBarCount = 5
        static let showVisualizerInNotch = true
        static let sensitivity = 0.0
        static let smoothing = 0.5
        static let contrast = 2.1

        static let preferredPlayer = PreferredPlayer.auto
        static let showSourceIcon = true
        static let showArtist = true

        static let heightAdjust = 0.0
        static let widthAdjust = 0.0
    }

    enum Section: CaseIterable { case general, appearance, glow, visualizer, playback, meeting, gestures, advanced }

    private init() {
        let d = UserDefaults.standard
        func v<T>(_ key: String, _ def: T) -> T { d.object(forKey: key) as? T ?? def }
        func e<T: RawRepresentable>(_ key: String, _ def: T) -> T where T.RawValue == String {
            d.string(forKey: key).flatMap(T.init(rawValue:)) ?? def
        }
        expandTrigger = e("expandTrigger", Default.expandTrigger)
        hoverDelay = v("hoverDelay", Default.hoverDelay)
        collapseDelay = v("collapseDelay", Default.collapseDelay)
        hapticFeedback = v("hapticFeedback", Default.hapticFeedback)
        showMenuBarIcon = v("showMenuBarIcon", Default.showMenuBarIcon)
        display = e("display", Default.display)
        keepVisibleWhenPaused = v("keepVisibleWhenPaused", Default.keepVisibleWhenPaused)
        fullScreenBehavior = e("fullScreenBehavior", Default.fullScreenBehavior)

        surfaceStyle = e("surfaceStyle", Default.surfaceStyle)
        cardSize = e("cardSize", Default.cardSize)
        cornerRadius = v("cornerRadius", Default.cornerRadius)
        accentSource = e("accentSource", Default.accentSource)
        customAccent = Color(hex: d.string(forKey: "customAccent") ?? "") ?? Default.customAccent
        showArtworkInNotch = v("showArtworkInNotch", Default.showArtworkInNotch)
        artworkPulse = v("artworkPulse", Default.artworkPulse)
        // "spiral" was the first version of Electric Leak
        collapsedStyle = d.string(forKey: "collapsedStyle") == "spiral" ? .leak : e("collapsedStyle", Default.collapsedStyle)
        electricIntensity = v("electricIntensity", Default.electricIntensity)
        scrollingTitles = v("scrollingTitles", Default.scrollingTitles)

        meetingMode = v("meetingMode", Default.meetingMode)
        pauseMusicOnCall = v("pauseMusicOnCall", Default.pauseMusicOnCall)
        resumeMusicAfterCall = v("resumeMusicAfterCall", Default.resumeMusicAfterCall)
        showCallTimer = v("showCallTimer", Default.showCallTimer)

        tapGestures = v("tapGestures", Default.tapGestures)
        tapSensitivity = v("tapSensitivity", Default.tapSensitivity)
        tapSwapSides = v("tapSwapSides", Default.tapSwapSides)

        neonEnabled = v("neonEnabled", Default.neonEnabled)
        neonIntensity = v("neonIntensity", Default.neonIntensity)
        neonSpread = v("neonSpread", Default.neonSpread)
        neonDriver = e("neonDriver", Default.neonDriver)
        neonFlow = v("neonFlow", Default.neonFlow)
        neonFlowSpeed = v("neonFlowSpeed", Default.neonFlowSpeed)
        neonRim = v("neonRim", Default.neonRim)

        visualizerStyle = e("visualizerStyle", Default.visualizerStyle)
        barCount = v("barCount", Default.barCount)
        notchBarCount = v("notchBarCount", Default.notchBarCount)
        showVisualizerInNotch = v("showVisualizerInNotch", Default.showVisualizerInNotch)
        sensitivity = v("sensitivity", Default.sensitivity)
        smoothing = v("smoothing", Default.smoothing)
        contrast = v("contrast", Default.contrast)

        preferredPlayer = e("preferredPlayer", Default.preferredPlayer)
        showSourceIcon = v("showSourceIcon", Default.showSourceIcon)
        showArtist = v("showArtist", Default.showArtist)

        heightAdjust = v("heightAdjust", Default.heightAdjust)
        widthAdjust = v("widthAdjust", Default.widthAdjust)
    }

    /// Restores one settings page to its defaults.
    func restore(_ section: Section) {
        switch section {
        case .general:
            expandTrigger = Default.expandTrigger
            hoverDelay = Default.hoverDelay
            collapseDelay = Default.collapseDelay
            hapticFeedback = Default.hapticFeedback
            showMenuBarIcon = Default.showMenuBarIcon
            display = Default.display
            keepVisibleWhenPaused = Default.keepVisibleWhenPaused
            fullScreenBehavior = Default.fullScreenBehavior
        case .appearance:
            surfaceStyle = Default.surfaceStyle
            cardSize = Default.cardSize
            cornerRadius = Default.cornerRadius
            accentSource = Default.accentSource
            customAccent = Default.customAccent
            showArtworkInNotch = Default.showArtworkInNotch
            artworkPulse = Default.artworkPulse
            collapsedStyle = Default.collapsedStyle
            electricIntensity = Default.electricIntensity
            scrollingTitles = Default.scrollingTitles
        case .glow:
            neonEnabled = Default.neonEnabled
            neonIntensity = Default.neonIntensity
            neonSpread = Default.neonSpread
            neonDriver = Default.neonDriver
            neonFlow = Default.neonFlow
            neonFlowSpeed = Default.neonFlowSpeed
            neonRim = Default.neonRim
        case .visualizer:
            visualizerStyle = Default.visualizerStyle
            barCount = Default.barCount
            notchBarCount = Default.notchBarCount
            showVisualizerInNotch = Default.showVisualizerInNotch
            sensitivity = Default.sensitivity
            smoothing = Default.smoothing
            contrast = Default.contrast
        case .playback:
            preferredPlayer = Default.preferredPlayer
            showSourceIcon = Default.showSourceIcon
            showArtist = Default.showArtist
        case .meeting:
            meetingMode = Default.meetingMode
            pauseMusicOnCall = Default.pauseMusicOnCall
            resumeMusicAfterCall = Default.resumeMusicAfterCall
            showCallTimer = Default.showCallTimer
        case .gestures:
            tapGestures = Default.tapGestures
            tapSensitivity = Default.tapSensitivity
            tapSwapSides = Default.tapSwapSides
        case .advanced:
            heightAdjust = Default.heightAdjust
            widthAdjust = Default.widthAdjust
        }
    }

    func resetToDefaults() {
        Section.allCases.forEach(restore)
    }

    // Launch at login (macOS 13+ login item API)
    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                Log.info("launch at login failed: \(error)")
            }
            objectWillChange.send()
        }
    }
}

// MARK: - Color helpers

extension Color {
    init?(hex: String) {
        let parts = hex.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 3 else { return nil }
        self = Color(.sRGB, red: parts[0], green: parts[1], blue: parts[2])
    }

    var hexString: String {
        guard let c = NSColor(self).usingColorSpace(.sRGB) else { return "" }
        return "\(c.redComponent),\(c.greenComponent),\(c.blueComponent)"
    }
}
