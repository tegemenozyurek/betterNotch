import AppKit
import Combine
import SwiftUI

/// Shared notch state (size, open/closed).
final class NotchState: ObservableObject {
    @Published var isExpanded = false
    @Published var notchSize = CGSize(width: 200, height: 32)
    @Published var hasHardwareNotch = false
    @Published var audioActive = false
    @Published var audioError: String?
    @Published var fullScreenActive = false
    @Published var flash: GestureFlash?

    /// Notch size with a small built-in bleed plus the user's fine-tune adjustments.
    /// macOS reports the notch a little smaller than the physical cutout, so we always
    /// cover a bit more; otherwise the real notch peeks out underneath.
    func fittedNotchSize(_ s: AppSettings) -> CGSize {
        let bleed: CGSize = hasHardwareNotch ? Layout.notchBleed : .zero
        return CGSize(width: max(80, notchSize.width + bleed.width + s.widthAdjust),
                      height: max(16, notchSize.height + bleed.height + s.heightAdjust))
    }
}

enum Layout {
    static let topRadius: CGFloat = 8          // top corners curving into the menu bar
    static let notchBleed = CGSize(width: 2, height: 2)   // always cover slightly more than the notch
    static let panelBody: CGFloat = 170        // expanded height below the notch
    static let electricWing: CGFloat = 9       // slim sides in the Electric style
    static let panelSize = CGSize(width: 680, height: 380)   // room for the glow

    static func wingWidth(notchHeight: CGFloat) -> CGFloat { notchHeight + 16 }
}

enum NotchGeometry {
    static func targetScreen(_ choice: DisplayChoice) -> NSScreen? {
        switch choice {
        case .notch:
            return NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens.first
        case .main:
            return NSScreen.screens.first ?? NSScreen.main
        }
    }

    /// Measures the notch from the screen, so it fits every notched Mac.
    static func notchSize(on screen: NSScreen) -> (CGSize, Bool) {
        if screen.safeAreaInsets.top > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            let width = screen.frame.width - left.width - right.width
            return (CGSize(width: width, height: screen.safeAreaInsets.top), true)
        }
        let menuBar = screen.frame.maxY - screen.visibleFrame.maxY
        return (CGSize(width: 200, height: max(menuBar, 24)), false)
    }
}

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class NotchWindowController {
    private let panel: NotchPanel
    private let state: NotchState
    private let player: NowPlayingModel
    private let settings: AppSettings
    private let meeting: MeetingDetector
    private var screen: NSScreen?
    private var tick = 0
    private var hoverTimer: Timer?
    private var insideSince: Date?
    private var outsideSince: Date?
    private var clickMonitor: Any?
    private var cancellables = Set<AnyCancellable>()
    /// `--preview-expanded`: keep the notch open (for screenshots and UI work).
    private let pinnedOpen = CommandLine.arguments.contains("--preview-expanded")
    /// `--preview-mode=music|audio|meeting`: pin what the notch shows (for screenshots and UI work).
    private let previewMode: NotchMode? = {
        guard let arg = CommandLine.arguments.first(where: { $0.hasPrefix("--preview-mode=") }) else { return nil }
        switch arg.dropFirst("--preview-mode=".count) {
        case "music": return .music
        case "audio": return .audio
        case "meeting": return .meeting
        default: return nil
        }
    }()

    init(state: NotchState, player: NowPlayingModel, settings: AppSettings, meeting: MeetingDetector, driver: SpectrumDriver) {
        self.state = state
        self.player = player
        self.settings = settings
        self.meeting = meeting

        panel = NotchPanel(
            contentRect: NSRect(origin: .zero, size: Layout.panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false      // NSPanel hides with the app by default: never do that
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.isMovable = false
        panel.ignoresMouseEvents = true
        // canJoinAllApplications keeps the panel in other apps' full screen spaces, so it
        // doesn't blink out while a window enters or leaves full screen.
        panel.collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .stationary,
                                    .fullScreenAuxiliary, .ignoresCycle]

        let root = NotchRootView(state: state, player: player, settings: settings, meeting: meeting, driver: driver,
                                 forceMode: previewMode)
        let host = FirstMouseHostingView(rootView: root)
        host.frame = NSRect(origin: .zero, size: Layout.panelSize)
        panel.contentView = host

        layout()
        panel.orderFrontRegardless()

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in self?.layout() }

        // Re-assert the panel the instant the space changes (entering/leaving full screen)
        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didActivateApplicationNotification] {
            ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self else { return }
                self.panel.orderFrontRegardless()
                self.updateFullScreen()
            }
        }

        settings.$display.dropFirst().receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.layout() }
            .store(in: &cancellables)

        settings.$fullScreenBehavior.dropFirst().receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.applyFullScreenVisibility() }
            .store(in: &cancellables)

        // Click-to-open: global mouse monitor (works without extra permissions)
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            self?.handleGlobalClick()
        }

        hoverTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.tickHover()
        }

        if pinnedOpen {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.expand() }
        }
    }

    private func layout() {
        guard let screen = NotchGeometry.targetScreen(settings.display) else { return }
        self.screen = screen
        let (size, hardware) = NotchGeometry.notchSize(on: screen)
        // Only publish real changes: re-publishing identical values re-renders the notch
        if state.notchSize != size { state.notchSize = size }
        if state.hasHardwareNotch != hardware { state.hasHardwareNotch = hardware }
        let p = Layout.panelSize
        let frame = NSRect(x: screen.frame.midX - p.width / 2, y: screen.frame.maxY - p.height,
                           width: p.width, height: p.height)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
        panel.orderFrontRegardless()
    }

    private var collapsedHotRect: NSRect? {
        guard let s = screen?.frame else { return nil }
        let notch = state.fittedNotchSize(settings)
        let wings = player.hasTrack || state.audioActive || meeting.isActive
        let side = settings.collapsedStyle.isSlim ? Layout.electricWing : Layout.wingWidth(notchHeight: notch.height)
        let w = notch.width + (wings ? 2 * side : 0)
        return NSRect(x: s.midX - w / 2, y: s.maxY - notch.height - 2, width: w, height: notch.height + 4)
    }

    private var expandedRect: NSRect? {
        guard let s = screen?.frame else { return nil }
        let notch = state.fittedNotchSize(settings)
        let w = settings.cardSize.width + 2 * Layout.topRadius
        let h = notch.height + Layout.panelBody
        return NSRect(x: s.midX - w / 2, y: s.maxY - h, width: w, height: h + 2).insetBy(dx: -12, dy: -12)
    }

    /// In a full screen app, hovering would cover the app's own toolbar: by default only a click opens it.
    private var hoverAllowed: Bool {
        settings.expandTrigger == .hover && !(state.fullScreenActive && settings.fullScreenBehavior != .normal)
    }

    private var hiddenForFullScreen: Bool {
        state.fullScreenActive && settings.fullScreenBehavior == .hide
    }

    private func handleGlobalClick() {
        guard !state.isExpanded, !hiddenForFullScreen,
              settings.expandTrigger == .click || state.fullScreenActive,
              let hot = collapsedHotRect, hot.contains(NSEvent.mouseLocation) else { return }
        expand()
    }

    // MARK: Full screen

    private func updateFullScreen() {
        let fs = Self.frontmostIsFullScreen(on: screen)
        if fs != state.fullScreenActive {
            state.fullScreenActive = fs
            applyFullScreenVisibility()
        }
    }

    private func applyFullScreenVisibility() {
        let hide = hiddenForFullScreen
        if hide && state.isExpanded { collapse() }
        let target: CGFloat = hide ? 0 : 1
        guard panel.alphaValue != target else { return }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            panel.animator().alphaValue = target
        }
    }

    /// True when the frontmost app has a window covering the whole notch screen.
    private static func frontmostIsFullScreen(on screen: NSScreen?) -> Bool {
        guard let screen, let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        let size = screen.frame.size
        for w in list {
            guard (w[kCGWindowOwnerPID as String] as? pid_t) == pid,
                  (w[kCGWindowLayer as String] as? Int) == 0,
                  let dict = w[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: dict) else { continue }
            if rect.width >= size.width && rect.height >= size.height { return true }
        }
        return false
    }

    private func expand() {
        state.isExpanded = true
        panel.ignoresMouseEvents = false
        player.refresh()
        if settings.hapticFeedback {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }

    private func collapse() {
        state.isExpanded = false
        panel.ignoresMouseEvents = true
    }

    /// Polls the mouse globally, so clicks pass through to the menu bar while closed.
    private func tickHover() {
        tick += 1
        if tick % 15 == 0 { updateFullScreen() }     // twice a second
        guard let hot = collapsedHotRect, let expanded = expandedRect else { return }
        let mouse = NSEvent.mouseLocation

        if state.isExpanded {
            if pinnedOpen || expanded.contains(mouse) {
                outsideSince = nil
            } else {
                if outsideSince == nil { outsideSince = Date() }
                if let t = outsideSince, Date().timeIntervalSince(t) >= settings.collapseDelay {
                    outsideSince = nil
                    collapse()
                }
            }
            return
        }

        // Never open while a mouse button is held (dragging or resizing a window)
        guard hoverAllowed, !hiddenForFullScreen, NSEvent.pressedMouseButtons == 0 else {
            insideSince = nil
            return
        }
        if hot.contains(mouse) {
            if insideSince == nil { insideSince = Date() }
            if let t = insideSince, Date().timeIntervalSince(t) >= settings.hoverDelay {
                insideSince = nil
                expand()
            }
        } else {
            insideSince = nil
        }
    }
}
