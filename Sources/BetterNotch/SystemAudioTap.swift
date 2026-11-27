import AudioToolbox
import CoreAudio
import Foundation

enum AudioTapError: Error {
    case osStatus(String, OSStatus)
}

/// Listens to the system's output audio with a Core Audio process tap (macOS 14.2+).
/// Nothing is recorded; samples are only used for the live FFT.
@available(macOS 14.2, *)
final class SystemAudioTap {
    /// mono samples, sample count, sample rate — called on the audio IO queue
    var onSamples: ((UnsafePointer<Float>, Int, Double) -> Void)?

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?
    private let ioQueue = DispatchQueue(label: "betterNotch.audio", qos: .userInteractive)
    private var sampleRate: Double = 48_000
    private var mono = [Float](repeating: 0, count: 8192)
    private var listenerInstalled = false

    func start() throws {
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        description.uuid = UUID()
        description.muteBehavior = .unmuted
        description.isPrivate = true
        description.name = "betterNotch"

        var tap = AudioObjectID(kAudioObjectUnknown)
        try check("CreateProcessTap", AudioHardwareCreateProcessTap(description, &tap))
        tapID = tap

        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyFormat,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        try check("TapFormat", AudioObjectGetPropertyData(tap, &addr, 0, nil, &size, &format))
        if format.mSampleRate > 0 { sampleRate = format.mSampleRate }
        Log.info("tap \(tap) format sr=\(format.mSampleRate) ch=\(format.mChannelsPerFrame) flags=\(format.mFormatFlags) bpf=\(format.mBytesPerFrame) id=\(format.mFormatID)")

        let outputUID = try Self.defaultOutputDeviceUID()
        let aggregate: [String: Any] = [
            kAudioAggregateDeviceNameKey: "betterNotch Tap",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapDriftCompensationKey: true,
                kAudioSubTapUIDKey: description.uuid.uuidString,
            ]],
        ]
        var agg = AudioObjectID(kAudioObjectUnknown)
        try check("CreateAggregate", AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &agg))
        aggregateID = agg
        Log.info("aggregate \(agg) output=\(outputUID)")

        try check("CreateIOProc", AudioDeviceCreateIOProcIDWithBlock(&ioProcID, agg, ioQueue) {
            [weak self] _, input, _, _, _ in
            self?.handle(input)
        })
        try check("DeviceStart", AudioDeviceStart(agg, ioProcID))
        Log.info("device started")

        installOutputChangeListener()
    }

    func stop() {
        if aggregateID != kAudioObjectUnknown {
            AudioDeviceStop(aggregateID, ioProcID)
            if let ioProcID { AudioDeviceDestroyIOProcID(aggregateID, ioProcID) }
            AudioHardwareDestroyAggregateDevice(aggregateID)
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID)
        }
        ioProcID = nil
        aggregateID = AudioObjectID(kAudioObjectUnknown)
        tapID = AudioObjectID(kAudioObjectUnknown)
    }

    // Rebuild the tap when the default output changes (e.g. headphones plugged in).
    private func installOutputChangeListener() {
        guard !listenerInstalled else { return }
        listenerInstalled = true
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &addr, .main) {
            [weak self] _, _ in
            guard let self else { return }
            self.stop()
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.3) {
                do { try self.start() } catch { NSLog("betterNotch: tap restart failed: \(error)") }
            }
        }
    }

    private func handle(_ input: UnsafePointer<AudioBufferList>) {
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        guard buffers.count > 0, let first = buffers.first, first.mData != nil else { return }

        let channels = Int(first.mNumberChannels)
        if buffers.count == 1 && channels >= 1 {
            // Interleaved
            let frames = Int(first.mDataByteSize) / (MemoryLayout<Float>.size * channels)
            guard frames > 0 else { return }
            ensureCapacity(frames)
            let src = first.mData!.assumingMemoryBound(to: Float.self)
            let inv = 1 / Float(channels)
            for f in 0..<frames {
                var sum: Float = 0
                for c in 0..<channels { sum += src[f * channels + c] }
                mono[f] = sum * inv
            }
            mono.withUnsafeBufferPointer { onSamples?($0.baseAddress!, frames, sampleRate) }
        } else {
            // Non-interleaved: one buffer per channel
            let frames = Int(first.mDataByteSize) / MemoryLayout<Float>.size
            guard frames > 0 else { return }
            ensureCapacity(frames)
            for f in 0..<frames { mono[f] = 0 }
            var used: Float = 0
            for buf in buffers {
                guard let data = buf.mData else { continue }
                let src = data.assumingMemoryBound(to: Float.self)
                let n = min(frames, Int(buf.mDataByteSize) / MemoryLayout<Float>.size)
                for f in 0..<n { mono[f] += src[f] }
                used += 1
            }
            if used > 1 { for f in 0..<frames { mono[f] /= used } }
            mono.withUnsafeBufferPointer { onSamples?($0.baseAddress!, frames, sampleRate) }
        }
    }

    private func ensureCapacity(_ n: Int) {
        if mono.count < n { mono = [Float](repeating: 0, count: n) }
    }

    private func check(_ what: String, _ status: OSStatus) throws {
        if status != noErr {
            Log.info("FAIL \(what) status=\(status)"); throw AudioTapError.osStatus(what, status) }
    }

    private static func defaultOutputDeviceUID() throws -> String {
        var device = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &device)
        guard status == noErr else { throw AudioTapError.osStatus("DefaultOutput", status) }

        var uid: Unmanaged<CFString>?
        size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        addr.mSelector = kAudioDevicePropertyDeviceUID
        status = AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &uid)
        guard status == noErr, let uid else { throw AudioTapError.osStatus("DeviceUID", status) }
        return uid.takeRetainedValue() as String
    }
}
