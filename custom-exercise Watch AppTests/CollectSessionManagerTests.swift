import XCTest
@testable import custom_exercise_Watch_App

final class CollectSessionManagerTests: XCTestCase {
    var sut: CollectSessionManager!
    var mockDetector: MockStrikeDetectorForCollect!

    override func setUp() {
        mockDetector = MockStrikeDetectorForCollect()
        sut = CollectSessionManager(
            detector: mockDetector,
            settings: AppSettings(defaults: UserDefaults(suiteName: "test.collect.\(UUID())")!)
        )
    }

    func test_startRecording_setsLabel_andIsRecording() {
        sut.startRecording(label: .jab)
        XCTAssertEqual(sut.currentLabel, .jab)
        XCTAssertTrue(sut.isRecording)
    }

    func test_detectedStrike_incrementsRepCount() {
        sut.startRecording(label: .jab)
        mockDetector.simulateStrike(peakG: 3.0)
        XCTAssertEqual(sut.repCounts[.jab], 1)
    }

    func test_stopRecording_stopsDetector() {
        sut.startRecording(label: .cross)
        sut.stopRecording()
        XCTAssertFalse(sut.isRecording)
        XCTAssertTrue(mockDetector.stopped)
    }

    func test_exportJSON_producesValidData() throws {
        sut.startRecording(label: .hook)
        mockDetector.simulateStrike(peakG: 4.0)
        sut.stopRecording()
        let data = try sut.exportJSON()
        let decoded = try JSONDecoder().decode([LabeledStrike].self, from: data)
        XCTAssertEqual(decoded.count, 1)
        XCTAssertEqual(decoded[0].label, "hook")
        XCTAssertEqual(decoded[0].peakG, 4.0, accuracy: 0.01)
    }
}

final class MockStrikeDetectorForCollect: StrikeDetector {
    private(set) var stopped = false
    private var onStrikeCallback: ((StrikeEvent) -> Void)?

    override func start(threshold: Double, wristSide: StrikeEvent.WristSide,
                        onStrike: @escaping (StrikeEvent) -> Void) {
        onStrikeCallback = onStrike
    }

    override func stop() {
        stopped = true
        onStrikeCallback = nil
    }

    func simulateStrike(peakG: Double) {
        let event = StrikeEvent(timestamp: Date(), peakG: peakG,
                                axisVector: SIMD3(0, 0, 1), window: [], wristSide: .left)
        onStrikeCallback?(event)
    }
}
