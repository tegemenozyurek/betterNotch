import Foundation

/// Reads the analyzer 60 times a second and publishes it to SwiftUI.
/// Only the visualizer views observe this, so the rest of the UI isn't redrawn.
final class SpectrumDriver: ObservableObject {
    @Published private(set) var bands = [Float](repeating: 0, count: SpectrumAnalyzer.bandCount)
    @Published private(set) var bass: Float = 0
    @Published private(set) var level: Float = 0

    private let analyzer: SpectrumAnalyzer
    private var timer: Timer?

    init(analyzer: SpectrumAnalyzer) {
        self.analyzer = analyzer
        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        let next = analyzer.snapshot(count: SpectrumAnalyzer.bandCount)
        var changed = false
        for i in 0..<next.count where abs(next[i] - bands[i]) > 0.002 { changed = true; break }
        guard changed else { return }
        bands = next
        bass = next[0..<8].reduce(0, +) / 8
        level = next.reduce(0, +) / Float(next.count)
    }

    /// Reduces the bands to the requested bar count.
    func resampled(_ count: Int) -> [Float] {
        let src = bands
        if count == src.count { return src }
        return (0..<count).map { i in
            let a = i * src.count / count
            let b = max(a + 1, (i + 1) * src.count / count)
            return src[a..<min(b, src.count)].max() ?? 0
        }
    }
}
