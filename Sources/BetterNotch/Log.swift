import Foundation

/// Minimal logger writing to ~/Library/Logs/betterNotch.log.
enum Log {
    private static let queue = DispatchQueue(label: "betterNotch.log")
    private static let url: URL = {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let u = dir.appendingPathComponent("betterNotch.log")
        try? Data().write(to: u)   // start fresh on each launch
        return u
    }()

    static func info(_ message: String) {
        let line = "\(Date().formatted(date: .omitted, time: .standard)) \(message)\n"
        queue.async {
            guard let h = try? FileHandle(forWritingTo: url) else { return }
            h.seekToEndOfFile()
            h.write(line.data(using: .utf8)!)
            try? h.close()
        }
    }
}
