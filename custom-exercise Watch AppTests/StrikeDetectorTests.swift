import XCTest
import CoreMotion
@testable import custom_exercise_Watch_App

final class StrikeDetectorTests: XCTestCase {
    var detector: StrikeDetector!
    var mockProvider: MockMotionProvider!

    override func setUp() {
        mockProvider = MockMotionProvider()
        detector = StrikeDetector(motionProvider: mockProvider)
    }

    override func tearDown() { detector.stop() }

    func test_detectsStrikeAboveThreshold() {
        var events: [StrikeEvent] = []
        let exp = expectation(description: "strike detected")
        detector.start(threshold: 2.5, wristSide: .left) { events.append($0); exp.fulfill() }
        mockProvider.emit(az: 3.0)
        wait(for: [exp], timeout: 1.0)
        XCTAssertEqual(events.count, 1)
        XCTAssertGreaterThan(events[0].peakG, 2.5)
    }

    func test_ignoresBelowThreshold() {
        var events: [StrikeEvent] = []
        detector.start(threshold: 2.5, wristSide: .left) { events.append($0) }
        mockProvider.emit(az: 1.0)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        XCTAssertEqual(events.count, 0)
    }

    func test_debouncesRapidSpikes() {
        var events: [StrikeEvent] = []
        let exp = expectation(description: "first strike detected")
        detector.start(threshold: 2.5, wristSide: .left) { events.append($0); if events.count == 1 { exp.fulfill() } }
        mockProvider.emit(az: 3.0, timestampOffset: 0.0)
        mockProvider.emit(az: 3.0, timestampOffset: 0.1)
        wait(for: [exp], timeout: 1.0)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        XCTAssertEqual(events.count, 1)
    }

    func test_twoStrikesAfterDebounce() {
        var events: [StrikeEvent] = []
        let exp = expectation(description: "two strikes detected")
        exp.expectedFulfillmentCount = 2
        detector.start(threshold: 2.5, wristSide: .left) { events.append($0); exp.fulfill() }
        mockProvider.emit(az: 3.0, timestampOffset: 0.0)
        mockProvider.emit(az: 3.0, timestampOffset: 0.25)
        wait(for: [exp], timeout: 2.0)
        XCTAssertEqual(events.count, 2)
    }
}

// MARK: - Test doubles

final class MockMotionProvider: MotionProvider {
    var isDeviceMotionAvailable = true
    private var handler: CMDeviceMotionHandler?
    private let sessionStart = Date().timeIntervalSinceReferenceDate

    func startDeviceMotionUpdates(to queue: OperationQueue, withHandler handler: @escaping CMDeviceMotionHandler) {
        self.handler = handler
    }

    func stopDeviceMotionUpdates() { handler = nil }

    func emit(ax: Double = 0, ay: Double = 0, az: Double = 0, timestampOffset: TimeInterval = 0) {
        let motion = MockDeviceMotion(ax: ax, ay: ay, az: az,
                                      timestamp: sessionStart + timestampOffset)
        handler?(motion, nil)
    }
}

final class MockDeviceMotion: CMDeviceMotion {
    private let _userAcc: CMAcceleration
    private let _ts: TimeInterval

    init(ax: Double, ay: Double, az: Double, timestamp: TimeInterval) {
        _userAcc = CMAcceleration(x: ax, y: ay, z: az)
        _ts = timestamp
        super.init()
    }

    required init?(coder: NSCoder) { nil }
    override var userAcceleration: CMAcceleration { _userAcc }
    override var rotationRate: CMRotationRate { CMRotationRate(x: 0, y: 0, z: 0) }
    override var timestamp: TimeInterval { _ts }
}
