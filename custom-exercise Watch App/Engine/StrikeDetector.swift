import CoreMotion
import Foundation

class StrikeDetector {
    private let motionProvider: MotionProvider
    private let queue = OperationQueue()
    private var ringBuffer: [(SensorSample, Double)] = []
    private let bufferCapacity = 100
    private var lastStrikeTimestamp: TimeInterval = -1
    private let minInterval: TimeInterval = 0.2
    private var onStrike: ((StrikeEvent) -> Void)?

    init(motionProvider: MotionProvider = CMMotionManager()) {
        self.motionProvider = motionProvider
        queue.maxConcurrentOperationCount = 1
        queue.name = "com.striker.detector"
    }

    func start(threshold: Double, wristSide: StrikeEvent.WristSide,
               onStrike: @escaping (StrikeEvent) -> Void) {
        self.onStrike = onStrike
        lastStrikeTimestamp = -1
        ringBuffer = []

        if let cm = motionProvider as? CMMotionManager {
            cm.deviceMotionUpdateInterval = 1.0 / 100.0
        }

        guard motionProvider.isDeviceMotionAvailable else { return }
        motionProvider.startDeviceMotionUpdates(to: queue) { [weak self] motion, _ in
            guard let self, let motion else { return }
            self.process(motion: motion, threshold: threshold, wristSide: wristSide)
        }
    }

    func stop() {
        motionProvider.stopDeviceMotionUpdates()
        onStrike = nil
        ringBuffer = []
    }

    private func process(motion: CMDeviceMotion, threshold: Double,
                         wristSide: StrikeEvent.WristSide) {
        let ua = motion.userAcceleration
        let rr = motion.rotationRate
        let sample = SensorSample(ax: ua.x, ay: ua.y, az: ua.z,
                                  gx: rr.x, gy: rr.y, gz: rr.z,
                                  timestamp: motion.timestamp)
        let magnitude = (ua.x * ua.x + ua.y * ua.y + ua.z * ua.z).squareRoot()

        ringBuffer.append((sample, magnitude))
        if ringBuffer.count > bufferCapacity { ringBuffer.removeFirst() }

        guard magnitude > threshold else { return }
        let now = motion.timestamp
        guard now - lastStrikeTimestamp >= minInterval else { return }
        lastStrikeTimestamp = now

        let window = ringBuffer.map(\.0)
        let axis = SIMD3<Double>(ua.x, ua.y, ua.z)
        let event = StrikeEvent(timestamp: Date(), peakG: magnitude,
                                axisVector: axis, window: window, wristSide: wristSide)

        DispatchQueue.main.async { [weak self] in
            self?.onStrike?(event)
        }
    }
}
