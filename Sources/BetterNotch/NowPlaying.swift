import AppKit
import SwiftUI

enum PlayerSource: Equatable {
    case spotify, music, system

    var bundleID: String? {
        switch self {
        case .spotify: return "com.spotify.client"
        case .music: return "com.apple.Music"
        case .system: return nil
        }
    }
}

enum MediaCommand: UInt32 {
    case play = 0, pause = 1, togglePlayPause = 2, stop = 3, next = 4, previous = 5
}

struct TrackSnapshot {
    var source: PlayerSource
    var title: String
    var artist: String
    var isPlaying: Bool
    var artworkURL: URL?
    var artworkData: Data?
    var artworkKey: String { "\(source)|\(title)|\(artist)" }
}

/// Tracks the current song and controls the player.
/// Spotify / Apple Music → AppleScript (works on macOS 15.4+ too).
/// Other apps → MediaRemote (Apple restricted reading info in 15.4; commands are attempted).
final class NowPlayingModel: ObservableObject {
    @Published private(set) var title = ""
    @Published private(set) var artist = ""
    @Published private(set) var artwork: NSImage?
    @Published private(set) var tint: Color = .white
    @Published private(set) var palette: [Color] = NowPlayingModel.defaultPalette
    var preferredPlayer: PreferredPlayer = .auto

    static let defaultPalette: [Color] = [
        Color(hue: 0.92, saturation: 0.7, brightness: 1),
        Color(hue: 0.75, saturation: 0.7, brightness: 1),
        Color(hue: 0.55, saturation: 0.7, brightness: 1),
    ]
    @Published private(set) var isPlaying = false
    @Published private(set) var source: PlayerSource?
    @Published private(set) var sourceIcon: NSImage?

    var hasTrack: Bool { !title.isEmpty }

    private let scriptQueue = DispatchQueue(label: "betterNotch.applescript")
    private var compiled: [String: NSAppleScript] = [:]   // sadece scriptQueue'da
    private var lastSource: PlayerSource?                  // sadece scriptQueue'da
    private var artworkKey = ""
    private var timer: Timer?
    private let mediaRemote = MediaRemote()

    func start() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    // MARK: Controls

    func togglePlayPause() {
        isPlaying.toggle()   // instant feedback
        send(.togglePlayPause, script: "playpause")
    }

    func next() { send(.next, script: "next track") }
    func previous() { send(.previous, script: "previous track") }

    private func send(_ command: MediaCommand, script: String) {
        let src = source
        scriptQueue.async { [weak self] in
            guard let self else { return }
            if let id = src?.bundleID, Self.isRunning(id) {
                _ = self.run("tell application id \"\(id)\" to \(script)")
            } else {
                self.mediaRemote.send(command)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { self.refresh() }
        }
    }

    // MARK: Polling

    func refresh() {
        let spotify = Self.isRunning("com.spotify.client")
        let music = Self.isRunning("com.apple.Music")

        scriptQueue.async { [weak self] in
            guard let self else { return }
            var candidates: [TrackSnapshot] = []
            if spotify, let s = self.querySpotify() { candidates.append(s) }
            if music, let s = self.queryMusic() { candidates.append(s) }

            let preferred: PlayerSource? = {
                switch self.preferredPlayer {
                case .auto: return nil
                case .spotify: return .spotify
                case .music: return .music
                }
            }()
            let chosen = candidates.first(where: { $0.source == preferred })
                ?? candidates.first(where: { $0.isPlaying })
                ?? candidates.first(where: { $0.source == self.lastSource })
                ?? candidates.first

            if var chosen {
                self.lastSource = chosen.source
                if chosen.source == .music, chosen.artworkKey != self.artworkKeyOnQueue {
                    chosen.artworkData = self.musicArtwork()
                }
                self.artworkKeyOnQueue = chosen.artworkKey
                DispatchQueue.main.async { self.apply(chosen) }
            } else {
                self.mediaRemote.fetch { snapshot in
                    DispatchQueue.main.async { self.apply(snapshot) }
                }
            }
        }
    }

    private var artworkKeyOnQueue = ""
    /// Consecutive empty polls. AppleScript sometimes returns nothing for a moment
    /// (app switching, track changes); only clear after a few misses so the notch doesn't flicker.
    private var missCount = 0

    private func apply(_ s: TrackSnapshot?) {
        guard let s else {
            missCount += 1
            guard missCount >= 3 else { return }
            if hasTrack {
                title = ""; artist = ""; artwork = nil; tint = .white; palette = Self.defaultPalette
                source = nil; sourceIcon = nil; artworkKey = ""
            }
            isPlaying = false
            return
        }
        missCount = 0
        if title != s.title { title = s.title }
        if artist != s.artist { artist = s.artist }
        if isPlaying != s.isPlaying { isPlaying = s.isPlaying }
        if source != s.source {
            source = s.source
            sourceIcon = s.source.bundleID.flatMap { id in
                NSWorkspace.shared.urlForApplication(withBundleIdentifier: id).map {
                    NSWorkspace.shared.icon(forFile: $0.path)
                }
            }
        }

        guard s.artworkKey != artworkKey else { return }
        if let data = s.artworkData, let img = NSImage(data: data) {
            artworkKey = s.artworkKey
            setArtwork(img)
        } else if let url = s.artworkURL {
            artworkKey = s.artworkKey
            URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
                guard let data, let img = NSImage(data: data) else { return }
                DispatchQueue.main.async {
                    guard self?.artworkKey == s.artworkKey else { return }
                    self?.setArtwork(img)
                }
            }.resume()
        } else if s.source != .music {
            artworkKey = s.artworkKey
            artwork = nil
            tint = .white
            palette = Self.defaultPalette
        }
    }

    private func setArtwork(_ img: NSImage) {
        artwork = img
        tint = img.vividAverageColor.map { Color(nsColor: $0) } ?? .white
        let colors = img.vividPalette.map { Color(nsColor: $0) }
        palette = colors.count >= 2 ? colors : Self.defaultPalette
    }

    // MARK: AppleScript

    private static let sep = "\u{1F}"

    private func querySpotify() -> TrackSnapshot? {
        let script = """
        set sep to ASCII character 31
        tell application id "com.spotify.client"
            try
                if player state is stopped then return "stopped"
                set t to current track
                return (player state as string) & sep & (name of t) & sep & (artist of t) & sep & (artwork url of t)
            on error
                return "stopped"
            end try
        end tell
        """
        guard let parts = run(script)?.stringValue?.components(separatedBy: Self.sep), parts.count >= 4 else { return nil }
        return TrackSnapshot(source: .spotify, title: parts[1], artist: parts[2],
                             isPlaying: parts[0] == "playing", artworkURL: URL(string: parts[3]))
    }

    private func queryMusic() -> TrackSnapshot? {
        let script = """
        set sep to ASCII character 31
        tell application id "com.apple.Music"
            try
                if player state is stopped then return "stopped"
                set t to current track
                return (player state as string) & sep & (name of t) & sep & (artist of t)
            on error
                return "stopped"
            end try
        end tell
        """
        guard let parts = run(script)?.stringValue?.components(separatedBy: Self.sep), parts.count >= 3 else { return nil }
        return TrackSnapshot(source: .music, title: parts[1], artist: parts[2], isPlaying: parts[0] == "playing")
    }

    private func musicArtwork() -> Data? {
        let script = """
        tell application id "com.apple.Music"
            try
                return data of artwork 1 of current track
            end try
        end tell
        """
        return run(script)?.data
    }

    private func run(_ source: String) -> NSAppleEventDescriptor? {
        let script: NSAppleScript
        if let cached = compiled[source] {
            script = cached
        } else {
            guard let s = NSAppleScript(source: source) else { return nil }
            var err: NSDictionary?
            s.compileAndReturnError(&err)
            if let err { NSLog("betterNotch AppleScript compile: \(err)"); return nil }
            compiled[source] = s
            script = s
        }
        var err: NSDictionary?
        let result = script.executeAndReturnError(&err)
        if let err {
            NSLog("betterNotch AppleScript: \(err)")
            return nil
        }
        return result
    }

    private static func isRunning(_ bundleID: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }
}

// MARK: - MediaRemote (gizli framework, dlopen ile)

final class MediaRemote {
    private typealias SendCommandFn = @convention(c) (UInt32, CFDictionary?) -> Bool
    private typealias GetInfoFn = @convention(c) (DispatchQueue, @escaping @convention(block) (CFDictionary?) -> Void) -> Void

    private let sendCommandFn: SendCommandFn?
    private let getInfoFn: GetInfoFn?

    init() {
        let handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW)
        sendCommandFn = handle.flatMap { dlsym($0, "MRMediaRemoteSendCommand") }
            .map { unsafeBitCast($0, to: SendCommandFn.self) }
        getInfoFn = handle.flatMap { dlsym($0, "MRMediaRemoteGetNowPlayingInfo") }
            .map { unsafeBitCast($0, to: GetInfoFn.self) }
    }

    func send(_ command: MediaCommand) {
        _ = sendCommandFn?(command.rawValue, nil)
    }

    func fetch(_ completion: @escaping (TrackSnapshot?) -> Void) {
        guard let getInfoFn else { completion(nil); return }
        getInfoFn(DispatchQueue.global(qos: .utility)) { dict in
            guard let info = dict as? [String: Any],
                  let title = info["kMRMediaRemoteNowPlayingInfoTitle"] as? String, !title.isEmpty
            else { completion(nil); return }
            let rate = (info["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? NSNumber)?.doubleValue ?? 0
            completion(TrackSnapshot(
                source: .system,
                title: title,
                artist: info["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? "",
                isPlaying: rate > 0,
                artworkData: info["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data))
        }
    }
}

// MARK: - Colors from album artwork

extension NSImage {
    /// Average artwork color, boosted to stay vivid on black.
    var vividAverageColor: NSColor? {
        guard let cg = cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let side = 8
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8,
                                  bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))

        // Weight saturated pixels more so gray/black areas don't wash it out
        var r = 0.0, g = 0.0, b = 0.0, wsum = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let pr = Double(pixels[i]) / 255, pg = Double(pixels[i + 1]) / 255, pb = Double(pixels[i + 2]) / 255
            let mx = max(pr, pg, pb), mn = min(pr, pg, pb)
            let w = 0.15 + (mx - mn) * mx
            r += pr * w; g += pg * w; b += pb * w; wsum += w
        }
        guard wsum > 0 else { return nil }
        let base = NSColor(srgbRed: r / wsum, green: g / wsum, blue: b / wsum, alpha: 1)
        var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
        base.getHue(&h, saturation: &s, brightness: &v, alpha: &a)
        if s < 0.12 { return .white }
        return NSColor(hue: h, saturation: min(1, s * 1.25), brightness: max(v, 0.85), alpha: 1)
    }

    /// Up to three distinct vivid colors from the artwork, for the neon gradient.
    var vividPalette: [NSColor] {
        guard let cg = cgImage(forProposedRect: nil, context: nil, hints: nil) else { return [] }
        let side = 16
        var px = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(data: &px, width: side, height: side, bitsPerComponent: 8,
                                  bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return [] }
        ctx.interpolationQuality = .medium
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))

        let buckets = 12
        var weight = [Double](repeating: 0, count: buckets)
        var sat = [Double](repeating: 0, count: buckets)
        for i in stride(from: 0, to: px.count, by: 4) {
            let c = NSColor(srgbRed: CGFloat(px[i]) / 255, green: CGFloat(px[i + 1]) / 255,
                            blue: CGFloat(px[i + 2]) / 255, alpha: 1)
            var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
            c.getHue(&h, saturation: &s, brightness: &v, alpha: &a)
            guard s > 0.18, v > 0.2 else { continue }
            let b = min(buckets - 1, Int(h * CGFloat(buckets)))
            let w = Double(s * v)
            weight[b] += w
            sat[b] += Double(s) * w
        }
        let order = weight.indices.sorted { weight[$0] > weight[$1] }
        guard let top = order.first, weight[top] > 0 else { return [] }
        var picked = [top]
        for b in order.dropFirst() where weight[b] > weight[top] * 0.12 {
            if picked.allSatisfy({ min(abs($0 - b), buckets - abs($0 - b)) >= 2 }) { picked.append(b) }
            if picked.count == 3 { break }
        }
        var colors = picked.map { b -> NSColor in
            let s = min(1, max(0.55, sat[b] / max(weight[b], 0.001)) * 1.15)
            return NSColor(hue: (CGFloat(b) + 0.5) / CGFloat(buckets), saturation: CGFloat(s), brightness: 1, alpha: 1)
        }
        if colors.count == 1, let c = colors.first {
            // Single-hue artwork: add neighbours so the glow still flows
            var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
            c.getHue(&h, saturation: &s, brightness: &v, alpha: &a)
            colors.append(NSColor(hue: (h + 0.08).truncatingRemainder(dividingBy: 1), saturation: s, brightness: 1, alpha: 1))
            colors.append(NSColor(hue: (h + 0.94).truncatingRemainder(dividingBy: 1), saturation: s * 0.8, brightness: 1, alpha: 1))
        }
        return colors
    }
}
