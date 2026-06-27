import XCTest
@testable import custom_exercise_Watch_App

final class StrikeEventTests: XCTestCase {
    func test_powerZone_light() {
        XCTAssertEqual(PowerZone(peakG: 1.5), .light)
    }

    func test_powerZone_medium() {
        XCTAssertEqual(PowerZone(peakG: 4.0), .medium)
    }

    func test_powerZone_heavy() {
        XCTAssertEqual(PowerZone(peakG: 7.0), .heavy)
    }

    func test_strikeEvent_defaultType_isUnknown() {
        let event = StrikeEvent(
            timestamp: Date(),
            peakG: 3.0,
            axisVector: SIMD3(0, 0, 1),
            window: [],
            wristSide: .left
        )
        XCTAssertEqual(event.type, .unknown)
        XCTAssertEqual(event.zone, .medium)
    }
}
