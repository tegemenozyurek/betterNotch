import AppKit
import CoreAudio

/// Detects calls (Meet, Zoom, Discord, Teams, FaceTime…) by watching which app uses the microphone.
/// Uses Core Audio process objects (macOS 14.2+) to name the app; falls back to "mic in use".
final class MeetingDetector: ObservableObject {
    struct CallApp: Equatable {
        let name: String
        let bundleID: String?
        let icon: NSImage?

        static func == (a: CallApp, b: CallApp) -> Bool { a.name == b.name && a.bundleID == b.bundleID }
    }

    @Published private(set) var isActive = false
    @Published private(set) var app: CallApp?
    @Published private(set) var startedAt: Date?
    @Published private(set) var micMuted = false
    @Published private(set) var canMute = false

    private var timer: Timer?
    private var activeSince: Date?
    private var inactiveSince: Date?
    private var savedVolume: Float32?

    /// System speech services that use the mic but aren't calls.
    private static let ignored: [String] = [
        "com.apple.CoreSpeech", "com.apple.corespeechd", "com.apple.SpeechRecognitionCore", "com.apple.assistantd",
        "com.apple.siri", "com.apple.dictation", "com.apple.accessibility", "com.apple.audio",
        "com.apple.Translate", "app.betternotch",
    ]

    private static let knownApps: [(prefix: String, name: String, appID: String)] = [
        ("us.zoom", "Zoom", "us.zoom.xos"),
        ("com.microsoft.teams", "Teams", "com.microsoft.teams2"),
        ("com.hnc.Discord", "Discord", "com.hnc.Discord"),
        ("com.apple.FaceTime", "FaceTime", "com.apple.FaceTime"),
        ("com.apple.avconferenced", "FaceTime", "com.apple.FaceTime"),
        ("com.cisco.webex", "Webex", "com.cisco.webexmeetingsapp"),
        ("com.tinyspeck.slackmacgap", "Slack", "com.tinyspeck.slackmacgap"),
        ("net.whatsapp.WhatsApp", "WhatsApp", "net.whatsapp.WhatsApp"),
        ("ru.keepcoder.Telegram", "Telegram", "ru.keepcoder.Telegram"),
        ("com.skype", "Skype", "com.skype.skype"),
        ("com.google.Chrome", "Chrome", "com.google.Chrome"),
        ("com.apple.Safari", "Safari", "com.apple.Safari"),
        ("com.apple.WebKit", "Safari", "com.apple.Safari"),
        ("company.thebrowser", "Arc", "company.thebrowser.Browser"),
        ("org.mozilla.firefox", "Firefox", "org.mozilla.firefox"),
        ("com.microsoft.edgemac", "Edge", "com.microsoft.edgemac"),
        ("com.brave.Browser", "Brave", "com.brave.Browser"),
        ("com.operasoftware", "Opera", "com.operasoftware.Opera"),
    ]

    func start() {
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in self?.poll() }
    }

    var displayName: String {
        guard let app else { return "Microphone in use" }
        return app.name
    }

    // MARK: Polling

    private func poll() {
        let users = Self.micUsers()
        let micBusy = users.map { !$0.isEmpty } ?? false
        let now = Date()

        // Small hysteresis so a brief mic glitch doesn't toggle the mode.
        if micBusy {
            inactiveSince = nil
            if activeSince == nil { activeSince = now }
            if !isActive, let t = activeSince, now.timeIntervalSince(t) >= 1.5 {
                isActive = true
                startedAt = t
            }
            let newApp = Self.resolveApp(users ?? [])
            if newApp != app { app = newApp }
        } else {
            activeSince = nil
            if inactiveSince == nil { inactiveSince = now }
            if isActive, let t = inactiveSince, now.timeIntervalSince(t) >= 2.5 {
                isActive = false
                startedAt = nil
                app = nil
                if micMuted { setMuted(false) }
            }
        }
        refreshMuteState()
    }

    private static func resolveApp(_ bundleIDs: [String]) -> CallApp? {
        for id in bundleIDs {
            if let known = knownApps.first(where: { id.hasPrefix($0.prefix) }) {
                return CallApp(name: known.name, bundleID: known.appID, icon: icon(for: known.appID))
            }
        }
        // Unknown app: use its own name and icon if it's a regular app
        if let id = bundleIDs.first,
           let running = NSRunningApplication.runningApplications(withBundleIdentifier: id).first,
           let name = running.localizedName {
            return CallApp(name: name, bundleID: id, icon: running.icon)
        }
        return nil
    }

    private static func icon(for bundleID: String) -> NSImage? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
            .map { NSWorkspace.shared.icon(forFile: $0.path) }
    }

    func openCallApp() {
        guard let id = app?.bundleID,
              let running = NSRunningApplication.runningApplications(withBundleIdentifier: id).first else { return }
        running.activate()
    }

    // MARK: Core Audio

    /// Bundle IDs of processes currently capturing audio input, or nil if the API is unavailable.
    private static func micUsers() -> [String]? {
        guard #available(macOS 14.2, *) else { return nil }
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &addr, 0, nil, &size) == noErr else { return nil }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &addr, 0, nil, &size, &ids) == noErr else { return nil }

        var result: [String] = []
        for pid in ids {
            var running: UInt32 = 0
            var s = UInt32(MemoryLayout<UInt32>.size)
            var a = AudioObjectPropertyAddress(
                mSelector: kAudioProcessPropertyIsRunningInput,
                mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
            guard AudioObjectGetPropertyData(pid, &a, 0, nil, &s, &running) == noErr, running != 0 else { continue }

            var bid: Unmanaged<CFString>?
            s = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            a.mSelector = kAudioProcessPropertyBundleID
            let id = AudioObjectGetPropertyData(pid, &a, 0, nil, &s, &bid) == noErr
                ? (bid?.takeRetainedValue() as String?) ?? "" : ""
            var unixPID: pid_t = 0
            s = UInt32(MemoryLayout<pid_t>.size)
            a.mSelector = kAudioProcessPropertyPID
            AudioObjectGetPropertyData(pid, &a, 0, nil, &s, &unixPID)
            if isCallCandidate(bundleID: id, pid: unixPID) { result.append(id) }
        }
        return result
    }

    /// Only real apps count as a call: known call apps (incl. browser helper processes) or
    /// regular, Dock-visible apps. Background services (Siri, dictation, "Hey Siri" listening,
    /// sound recognition…) keep the mic open all the time and must never look like a call.
    private static func isCallCandidate(bundleID id: String, pid: pid_t) -> Bool {
        let lower = id.lowercased()
        if id.isEmpty || ignored.contains(where: { lower.hasPrefix($0.lowercased()) }) { return false }
        if knownApps.contains(where: { lower.hasPrefix($0.prefix.lowercased()) }) { return true }
        guard pid > 0, let app = NSRunningApplication(processIdentifier: pid) else { return false }
        return app.activationPolicy == .regular
    }

    private static func defaultInputDevice() -> AudioObjectID? {
        var dev = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev) == noErr,
              dev != kAudioObjectUnknown else { return nil }
        return dev
    }

    private static func defaultInputRunning() -> Bool {
        guard let dev = defaultInputDevice() else { return false }
        var running: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        return AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &running) == noErr && running != 0
    }

    // MARK: Mic mute (system-wide, works with every call app)

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeInput,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    private func refreshMuteState() {
        guard let dev = Self.defaultInputDevice() else { canMute = false; return }
        var addr = Self.address(kAudioDevicePropertyMute)
        var settable: DarwinBoolean = false
        if AudioObjectHasProperty(dev, &addr), AudioObjectIsPropertySettable(dev, &addr, &settable) == noErr, settable.boolValue {
            var v: UInt32 = 0
            var size = UInt32(MemoryLayout<UInt32>.size)
            AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &v)
            if !canMute { canMute = true }
            if micMuted != (v != 0) { micMuted = v != 0 }
            return
        }
        var vol = Self.address(kAudioDevicePropertyVolumeScalar)
        let ok = AudioObjectHasProperty(dev, &vol)
            && AudioObjectIsPropertySettable(dev, &vol, &settable) == noErr && settable.boolValue
        if canMute != ok { canMute = ok }
    }

    func toggleMute() { setMuted(!micMuted) }

    private func setMuted(_ muted: Bool) {
        guard let dev = Self.defaultInputDevice() else { return }
        var addr = Self.address(kAudioDevicePropertyMute)
        var settable: DarwinBoolean = false
        if AudioObjectHasProperty(dev, &addr), AudioObjectIsPropertySettable(dev, &addr, &settable) == noErr, settable.boolValue {
            var v: UInt32 = muted ? 1 : 0
            AudioObjectSetPropertyData(dev, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &v)
        } else {
            // Fallback: input volume to zero and back
            var vol = Self.address(kAudioDevicePropertyVolumeScalar)
            var size = UInt32(MemoryLayout<Float32>.size)
            if muted {
                var current: Float32 = 1
                AudioObjectGetPropertyData(dev, &vol, 0, nil, &size, &current)
                savedVolume = current
                var zero: Float32 = 0
                AudioObjectSetPropertyData(dev, &vol, 0, nil, size, &zero)
            } else {
                var restore = savedVolume ?? 0.75
                AudioObjectSetPropertyData(dev, &vol, 0, nil, size, &restore)
                savedVolume = nil
            }
        }
        micMuted = muted
    }
}
