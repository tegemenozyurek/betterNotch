import AppKit
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings.shared
    private let state = NotchState()
    private let player = NowPlayingModel()
    private let analyzer = SpectrumAnalyzer()
    private lazy var driver = SpectrumDriver(analyzer: analyzer)
    private var audioTap: AnyObject?
    private var windowController: NotchWindowController?
    private var statusItem: NSStatusItem?
    private var levelTimer: Timer?
    private var lastLoudAt = Date.distantPast
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        player.preferredPlayer = settings.preferredPlayer
        windowController = NotchWindowController(state: state, player: player, settings: settings, driver: driver)
        player.start()
        startAudio()
        setupStatusItem()
        bindSettings()

        // Is any audio playing? (shows the visualizer even when the source app is unknown)
        levelTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.analyzer.level > 0.003 { self.lastLoudAt = Date() }
            let active = Date().timeIntervalSince(self.lastLoudAt) < 2.5
            if active != self.state.audioActive { self.state.audioActive = active }
        }
    }

    /// Opening the app again (e.g. from the Desktop) brings up Settings.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        if #available(macOS 14.2, *), let tap = audioTap as? SystemAudioTap {
            tap.stop()
        }
    }

    private func bindSettings() {
        Publishers.CombineLatest3(settings.$sensitivity, settings.$smoothing, settings.$contrast)
            .sink { [analyzer] sens, smooth, contrast in
                analyzer.configure(gainDB: Float(sens), smoothing: Float(smooth), contrast: Float(contrast))
            }
            .store(in: &cancellables)

        settings.$showMenuBarIcon
            .sink { [weak self] visible in self?.statusItem?.isVisible = visible }
            .store(in: &cancellables)

        settings.$preferredPlayer
            .sink { [weak self] p in
                self?.player.preferredPlayer = p
                self?.player.refresh()
            }
            .store(in: &cancellables)
    }

    private func startAudio() {
        guard #available(macOS 14.2, *) else {
            state.audioError = "The visualizer needs macOS 14.2 or later"
            return
        }
        let tap = SystemAudioTap()
        tap.onSamples = { [analyzer] samples, count, rate in
            analyzer.process(samples, count: count, sampleRate: rate)
        }
        audioTap = tap
        // AudioDeviceStart blocks while the permission prompt is open: keep it off the main thread.
        DispatchQueue.global(qos: .userInitiated).async { [state] in
            do {
                try tap.start()
            } catch {
                Log.info("audio tap failed: \(error)")
                DispatchQueue.main.async { state.audioError = "Couldn't read system audio" }
            }
        }
    }

    @objc private func openSettings() {
        SettingsWindowController.shared.show()
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "music.note", accessibilityDescription: "betterNotch")
        let menu = NSMenu()
        let title = NSMenuItem(title: "betterNotch", action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        menu.addItem(.separator())
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit betterNotch", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        item.isVisible = settings.showMenuBarIcon
        statusItem = item
    }
}
