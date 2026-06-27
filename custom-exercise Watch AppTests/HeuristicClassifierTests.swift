import XCTest
@testable import custom_exercise_Watch_App

final class HeuristicClassifierTests: XCTestCase {
    let sut = HeuristicClassifier()

    func makeEvent(ax: Double, ay: Double, az: Double, peakG: Double = 3.5,
                   sampleCount: Int = 8,
                   wristSide: StrikeEvent.WristSide = .left) -> StrikeEvent {
        let samples = (0..<sampleCount).map { _ in
            SensorSample(ax: ax, ay: ay, az: az, gx: 0, gy: 0, gz: 0, timestamp: 0)
        }
        return StrikeEvent(timestamp: Date(), peakG: peakG,
                           axisVector: SIMD3(ax, ay, az), window: samples, wristSide: wristSide)
    }

    func test_zAxis_orthodoxLeftWrist_isJab() {
        let e = makeEvent(ax: 0.1, ay: 0.2, az: 3.5)
        XCTAssertEqual(sut.classify(e, stance: .orthodox), .jab)
    }

    func test_zAxis_orthodoxRightWrist_isCross() {
        let e = makeEvent(ax: 0.1, ay: 0.2, az: 3.5, wristSide: .right)
        XCTAssertEqual(sut.classify(e, stance: .orthodox), .cross)
    }

    func test_xAxisDominant_isHook() {
        let e = makeEvent(ax: 3.5, ay: 0.1, az: 0.2)
        XCTAssertEqual(sut.classify(e, stance: .orthodox), .hook)
    }

    func test_yAxisWithZ_isUppercut() {
        let e = makeEvent(ax: 0.1, ay: 2.8, az: 1.0)
        XCTAssertEqual(sut.classify(e, stance: .orthodox), .uppercut)
    }

    func test_longWindow_lowPeakG_isKick() {
        let e = makeEvent(ax: 0.3, ay: 0.3, az: 2.7, peakG: 2.7, sampleCount: 25)
        XCTAssertEqual(sut.classify(e, stance: .orthodox), .kick)
    }

    func test_southpaw_leftWrist_isCross() {
        let e = makeEvent(ax: 0.1, ay: 0.1, az: 3.5)
        XCTAssertEqual(sut.classify(e, stance: .southpaw), .cross)
    }
}
