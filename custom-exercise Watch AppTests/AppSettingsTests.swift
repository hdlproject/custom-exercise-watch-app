import XCTest
@testable import custom_exercise_Watch_App

final class AppSettingsTests: XCTestCase {
    var sut: AppSettings!

    override func setUp() {
        let defaults = UserDefaults(suiteName: "test.AppSettings.\(UUID())")!
        sut = AppSettings(defaults: defaults)
    }

    func test_defaults() {
        XCTAssertEqual(sut.detectionThresholdG, 2.5)
        XCTAssertEqual(sut.roundDurationSeconds, 180.0)
        XCTAssertEqual(sut.restDurationSeconds, 60.0)
        XCTAssertNil(sut.wristOverride)
        XCTAssertEqual(sut.defaultStance, .orthodox)
    }

    func test_persistsThreshold() {
        sut.detectionThresholdG = 3.0
        XCTAssertEqual(sut.detectionThresholdG, 3.0)
    }

    func test_persistsWristOverride() {
        sut.wristOverride = .right
        XCTAssertEqual(sut.wristOverride, .right)
    }
}
