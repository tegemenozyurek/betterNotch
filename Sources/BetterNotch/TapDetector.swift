import Foundation
import IOKit
import IOKit.hid

/// Detects double taps on the MacBook chassis, left or right of the trackpad,
/// using the built-in accelerometer + gyroscope (Apple Silicon SPU sensors, no root needed).
///
/// - A tap is a sharp spike in acceleration once gravity is removed.
/// - The side comes from which way the base rocks (gyroscope) at the moment of the tap.
/// - Two taps on the same side within `doubleTapWindow` fire the event.
final class TapDetector: ObservableObject {
    enum Side: String { case left, right }

    /// Fired on the main thread for every double tap.
    var onDoubleTap: ((Side) -> Void)?
    /// Fired on the main thread for every single tap (used by the calibration / test UI).
    var onTap: ((Side, Float) -> Void)?

    @Published private(set) var isRunning = false
    @Published private(set) var available = true

    // Settings (main thread)
    var sensitivity: Float = 0.5 { didSet { updateThreshold() } }   // 0…1
    var calibration: TapCalibration = .load()

    // A deliberate double tap is an isolated pair: quiet before, two taps close together,
    // quiet after. Typing makes a steady stream of small bumps, which never fits that pattern.
    private let minPairGap: TimeInterval = 0.12
    private let maxPairGap: TimeInterval = 0.45
    private let quietBefore: TimeInterval = 0.6
    private let quietAfter: TimeInterval = 0.3
    private let minGap: TimeInterval = 0.09
    private var previousTapTime: TimeInterval = 0
    private var fireWork: DispatchWorkItem?

    private var manager: IOHIDManager?
    private var buffers: [UnsafeMutablePointer<UInt8>] = []
    private let lock = NSLock()

    // Signal state (HID callback thread = main run loop)
    private var gravity = SIMD3<Double>(0, 0, -1)
    private var gyro = SIMD3<Double>(0, 0, 0)
    private var gyroPeak = SIMD3<Double>(0, 0, 0)
    private var threshold: Double = 0.06          // in g
    private var lastTapTime: TimeInterval = 0
    private var pending: (side: Side, time: TimeInterval)?
    private var collecting: (until: TimeInterval, strength: Double)?

    init() { updateThreshold() }

    private func updateThreshold() {
        // sensitivity 0 → 0.16 g (firm knock), 1 → 0.025 g (light tap)
        threshold = Double(0.16 - 0.135 * sensitivity)
    }

    func start() {
        guard manager == nil else { return }
        Self.wakeSensors()
        let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matches: [[String: Int]] = [
            [kIOHIDPrimaryUsagePageKey: 0xFF00, kIOHIDPrimaryUsageKey: 3],   // accelerometer
            [kIOHIDPrimaryUsagePageKey: 0xFF00, kIOHIDPrimaryUsageKey: 9],   // gyroscope
        ]
        IOHIDManagerSetDeviceMatchingMultiple(mgr, matches as CFArray)
        guard IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess,
              let devices = IOHIDManagerCopyDevices(mgr) as? Set<IOHIDDevice>, !devices.isEmpty else {
            Log.info("tap: motion sensors unavailable")
            available = false
            return
        }
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        var usedUsages = Set<Int>()
        // There can be more than one sensor of a kind (base and lid); mixing them would
        // look like motion, so use one accelerometer and one gyroscope.
        let sorted = devices.sorted {
            (IOHIDDeviceGetProperty($0, kIOHIDLocationIDKey as CFString) as? Int ?? 0)
                < (IOHIDDeviceGetProperty($1, kIOHIDLocationIDKey as CFString) as? Int ?? 0)
        }
        for device in sorted {
            let usage = IOHIDDeviceGetProperty(device, kIOHIDPrimaryUsageKey as CFString) as? Int ?? 0
            guard !usedUsages.contains(usage) else { continue }
            usedUsages.insert(usage)
            guard IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else { continue }
            let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
            buffers.append(buf)
            let callback: IOHIDReportCallback = usage == 9
                ? { ctx, _, _, _, _, report, len in
                    Unmanaged<TapDetector>.fromOpaque(ctx!).takeUnretainedValue().handleGyro(report, len)
                }
                : { ctx, _, _, _, _, report, len in
                    Unmanaged<TapDetector>.fromOpaque(ctx!).takeUnretainedValue().handleAccel(report, len)
                }
            IOHIDDeviceRegisterInputReportCallback(device, buf, 64, callback, ctx)
            IOHIDDeviceScheduleWithRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        }
        manager = mgr
        isRunning = true
        Log.info("tap: listening on \(devices.count) motion sensors")
    }

    func stop() {
        guard let mgr = manager else { return }
        IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        manager = nil
        buffers.forEach { $0.deallocate() }
        buffers.removeAll()
        isRunning = false
    }

    // MARK: Signal processing

    private static func vector(_ report: UnsafeMutablePointer<UInt8>, _ len: Int, scale: Double) -> SIMD3<Double>? {
        guard len >= 18 else { return nil }
        func i32(_ o: Int) -> Int32 {
            Int32(bitPattern: UInt32(report[o]) | UInt32(report[o + 1]) << 8 | UInt32(report[o + 2]) << 16 | UInt32(report[o + 3]) << 24)
        }
        return SIMD3(Double(i32(6)), Double(i32(10)), Double(i32(14))) / scale
    }

    private func handleGyro(_ report: UnsafeMutablePointer<UInt8>, _ len: Int) {
        guard let g = Self.vector(report, len, scale: 65536) else { return }
        gyro = g
        if collecting != nil {
            // keep the strongest rotation seen during the tap
            for i in 0..<3 where abs(g[i]) > abs(gyroPeak[i]) { gyroPeak[i] = g[i] }
        }
    }

    private func handleAccel(_ report: UnsafeMutablePointer<UInt8>, _ len: Int) {
        guard let a = Self.vector(report, len, scale: 65536) else { return }   // in g
        let now = ProcessInfo.processInfo.systemUptime

        // Slow low-pass = gravity; what's left is motion.
        gravity = gravity * 0.995 + a * 0.005
        let motion = a - gravity
        let strength = (motion * motion).sum().squareRoot()

        if var c = collecting {
            c.strength = max(c.strength, strength)
            collecting = c
            if now >= c.until { finishTap(at: now, strength: c.strength) }
            return
        }
        guard strength > threshold, now - lastTapTime > minGap else { return }
        // Start collecting the gyroscope response for a few milliseconds
        gyroPeak = gyro
        collecting = (until: now + 0.035, strength: strength)
    }

    private func finishTap(at now: TimeInterval, strength: Double) {
        collecting = nil
        let gapFromLast = now - lastTapTime
        let quietBeforeLast = lastTapTime - previousTapTime
        previousTapTime = lastTapTime
        lastTapTime = now
        let side = calibration.side(for: gyroPeak)
        lastPeak = gyroPeak
        onTap?(side, Float(strength))

        // Any new tap cancels a double tap that was waiting for its quiet-after period.
        if fireWork != nil {
            fireWork?.cancel()
            fireWork = nil
            pending = nil
            return
        }

        if let p = pending, p.side == side,
           gapFromLast >= minPairGap, gapFromLast <= maxPairGap,
           quietBeforeLast >= quietBefore {
            pending = nil
            let work = DispatchWorkItem { [weak self] in
                self?.fireWork = nil
                self?.onDoubleTap?(side)
            }
            fireWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + quietAfter, execute: work)
        } else {
            pending = (side, now)
        }
    }

    /// Gyroscope peak of the most recent tap (used to calibrate).
    private(set) var lastPeak = SIMD3<Double>(0, 0, 0)

    /// Calibration: call after the user taps on the right side.
    func calibrateRight() {
        calibration = TapCalibration.from(rightTapPeak: lastPeak)
        calibration.save()
    }

    func resetCalibration() {
        calibration = TapCalibration()
        calibration.save()
    }

    /// Asks the sensor driver to start reporting (it's idle until someone asks).
    private static func wakeSensors() {
        var it: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleSPUHIDDriver"), &it) == KERN_SUCCESS else { return }
        var s = IOIteratorNext(it)
        while s != 0 {
            IORegistryEntrySetCFProperty(s, "SensorPropertyReportingState" as CFString, 1 as CFNumber)
            IORegistryEntrySetCFProperty(s, "SensorPropertyPowerState" as CFString, 1 as CFNumber)
            IORegistryEntrySetCFProperty(s, "ReportInterval" as CFString, 1000 as CFNumber)
            IOObjectRelease(s)
            s = IOIteratorNext(it)
        }
        IOObjectRelease(it)
    }
}

/// Which gyroscope axis and sign means "right side". Defaults to the y axis, positive.
struct TapCalibration: Codable, Equatable {
    var axis = 1
    var rightSign = 1.0
    var calibrated = false

    func side(for peak: SIMD3<Double>) -> TapDetector.Side {
        (peak[axis] * rightSign) >= 0 ? .right : .left
    }

    static func from(rightTapPeak p: SIMD3<Double>) -> TapCalibration {
        let axis = (0..<3).max { abs(p[$0]) < abs(p[$1]) } ?? 1
        return TapCalibration(axis: axis, rightSign: p[axis] >= 0 ? 1 : -1, calibrated: true)
    }

    static func load() -> TapCalibration {
        guard let d = UserDefaults.standard.data(forKey: "tapCalibration"),
              let c = try? JSONDecoder().decode(TapCalibration.self, from: d) else { return TapCalibration() }
        return c
    }

    func save() {
        if let d = try? JSONEncoder().encode(self) { UserDefaults.standard.set(d, forKey: "tapCalibration") }
    }
}
