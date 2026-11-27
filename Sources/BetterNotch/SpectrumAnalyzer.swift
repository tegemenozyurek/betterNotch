import Accelerate
import Foundation

/// Splits incoming audio into log-spaced frequency bands with an FFT (bass left, treble right).
/// `process` runs on the audio queue, `snapshot` on the main thread.
final class SpectrumAnalyzer {
    static let bandCount = 64

    private let fftSize = 2048
    private let log2n = vDSP_Length(11)
    private let hop = 512
    private let minFreq: Double = 50
    private let maxFreq: Double = 16_000

    private let fftSetup: FFTSetup
    private let window: [Float]
    private var ring: [Float]
    private var writeIndex = 0
    private var sinceAnalysis = 0
    private var frame: [Float]
    private var real: [Float]
    private var imag: [Float]
    private var magnitudes: [Float]
    private var bandRanges: [Range<Int>] = []
    private var tilt: [Float] = []
    private var configuredRate: Double = 0
    private var smoothed = [Float](repeating: 0, count: SpectrumAnalyzer.bandCount)
    private var reference: Float = 0.5   // automatic gain reference

    // User settings (written from main, read on the audio queue)
    private var gainDB: Float = 0
    private var attack: Float = 0.65
    private var release: Float = 0.18
    private var contrast: Float = 2.1

    func configure(gainDB: Float, smoothing: Float, contrast: Float) {
        self.gainDB = gainDB
        self.attack = 0.9 - 0.5 * smoothing     // 0.9 … 0.4
        self.release = 0.4 - 0.33 * smoothing   // 0.4 … 0.07
        self.contrast = contrast
    }
    private var rms: Float = 0

    private let lock = NSLock()
    private var published = [Float](repeating: 0, count: SpectrumAnalyzer.bandCount)
    private var publishedLevel: Float = 0

    init() {
        fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))!
        window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized,
                             count: fftSize, isHalfWindow: false)
        ring = [Float](repeating: 0, count: fftSize)
        frame = [Float](repeating: 0, count: fftSize)
        real = [Float](repeating: 0, count: fftSize / 2)
        imag = [Float](repeating: 0, count: fftSize / 2)
        magnitudes = [Float](repeating: 0, count: fftSize / 2)
    }

    deinit { vDSP_destroy_fftsetup(fftSetup) }

    /// Current loudness (RMS), 0...1
    var level: Float {
        lock.lock(); defer { lock.unlock() }
        return publishedLevel
    }

    /// Reduces the bands to the requested count (max of each group).
    func snapshot(count: Int) -> [Float] {
        lock.lock()
        let src = published
        lock.unlock()
        if count == src.count { return src }
        var out = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let a = i * src.count / count
            let b = max(a + 1, (i + 1) * src.count / count)
            var m: Float = 0
            for j in a..<min(b, src.count) { m = max(m, src[j]) }
            out[i] = m
        }
        return out
    }

    func process(_ samples: UnsafePointer<Float>, count: Int, sampleRate: Double) {
        if sampleRate != configuredRate { configure(sampleRate: sampleRate) }

        var sumSq: Float = 0
        let mask = fftSize - 1
        for i in 0..<count {
            let s = samples[i]
            ring[writeIndex] = s
            writeIndex = (writeIndex + 1) & mask
            sumSq += s * s
        }
        let blockRMS = sqrt(sumSq / Float(max(count, 1)))
        rms = max(blockRMS, rms * 0.85)

        sinceAnalysis += count
        if sinceAnalysis >= hop {
            sinceAnalysis = 0
            analyze()
        }
    }

    private func configure(sampleRate: Double) {
        configuredRate = sampleRate
        let binWidth = sampleRate / Double(fftSize)
        let half = fftSize / 2
        let top = min(maxFreq, sampleRate / 2 * 0.95)
        let n = Self.bandCount

        var edges = [Int](repeating: 0, count: n + 1)
        for k in 0...n {
            let f = minFreq * pow(top / minFreq, Double(k) / Double(n))
            edges[k] = Int((f / binWidth).rounded())
        }
        edges[0] = max(1, edges[0])
        for k in 1...n { edges[k] = max(edges[k], edges[k - 1] + 1) }   // at least one bin per band
        for k in 0...n { edges[k] = min(edges[k], half) }

        bandRanges = (0..<n).map { edges[$0]..<max(edges[$0] + 1, edges[$0 + 1]) }
        // Treble is weaker in music: compensate with ~3 dB per octave
        tilt = (0..<n).map { k in
            let fc = minFreq * pow(top / minFreq, (Double(k) + 0.5) / Double(n))
            return Float(max(0, 3.0 * log2(fc / 150)))
        }
    }

    private func analyze() {
        let half = fftSize / 2

        // Unroll the ring buffer (oldest sample first)
        let tail = fftSize - writeIndex
        ring.withUnsafeBufferPointer { r in
            frame.withUnsafeMutableBufferPointer { f in
                f.baseAddress!.update(from: r.baseAddress! + writeIndex, count: tail)
                if writeIndex > 0 {
                    (f.baseAddress! + tail).update(from: r.baseAddress!, count: writeIndex)
                }
            }
        }
        vDSP.multiply(frame, window, result: &frame)

        real.withUnsafeMutableBufferPointer { rp in
            imag.withUnsafeMutableBufferPointer { ip in
                var split = DSPSplitComplex(realp: rp.baseAddress!, imagp: ip.baseAddress!)
                frame.withUnsafeBytes { raw in
                    vDSP_ctoz(raw.bindMemory(to: DSPComplex.self).baseAddress!, 2,
                              &split, 1, vDSP_Length(half))
                }
                vDSP_fft_zrip(fftSetup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                split.imagp[0] = 0   // Nyquist is packed here, ignore it
                magnitudes.withUnsafeMutableBufferPointer { mp in
                    vDSP_zvabs(&split, 1, mp.baseAddress!, 1, vDSP_Length(half))
                }
            }
        }

        // Scale so a full-scale sine is ≈ 1.0
        let scale: Float = 2.0 / Float(fftSize)
        var raw = [Float](repeating: 0, count: Self.bandCount)
        var frameMax: Float = 0
        for (b, range) in bandRanges.enumerated() {
            var m: Float = 0
            for i in range { m = max(m, magnitudes[i]) }
            let db = 20 * log10(m * scale + 1e-9) + tilt[b] + gainDB
            let v = max(0, (db + 56) / 50)      // -56 dB → 0, -6 dB → 1
            raw[b] = v
            frameMax = max(frameMax, v)
        }

        // Automatic gain: full bars regardless of volume
        reference = max(frameMax, reference * 0.996, 0.45)

        for b in 0..<Self.bandCount {
            let target = pow(min(1, raw[b] / reference), contrast)
            let s = smoothed[b]
            // rise fast, fall slow
            smoothed[b] = target > s ? s + (target - s) * attack : s + (target - s) * release
        }

        lock.lock()
        published = smoothed
        publishedLevel = rms
        lock.unlock()
    }
}
