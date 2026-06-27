import XCTest
@testable import custom_exercise_Watch_App

final class MetricsAggregatorTests: XCTestCase {
    var sut: MetricsAggregator!

    override func setUp() {
        sut = MetricsAggregator()
        sut.startRound()
    }

    func makeEvent(peakG: Double = 3.0, type: StrikeType = .jab,
                   secondsAgo: Double = 0) -> StrikeEvent {
        var e = StrikeEvent(timestamp: Date().addingTimeInterval(-secondsAgo),
                            peakG: peakG, axisVector: SIMD3(0, 0, 1),
                            window: [], wristSide: .left)
        e.type = type
        return e
    }

    func test_recordIncrementsCount() {
        sut.record(makeEvent())
        XCTAssertEqual(sut.totalStrikes, 1)
        XCTAssertEqual(sut.strikesThisRound, 1)
    }

    func test_peakGTracked() {
        sut.record(makeEvent(peakG: 3.0))
        sut.record(makeEvent(peakG: 5.0))
        XCTAssertEqual(sut.peakGForce, 5.0)
    }

    func test_avgGComputed() {
        sut.record(makeEvent(peakG: 3.0))
        sut.record(makeEvent(peakG: 5.0))
        XCTAssertEqual(sut.avgGForce, 4.0, accuracy: 0.01)
    }

    func test_comboDetected() {
        sut.record(makeEvent(secondsAgo: 1.8))
        sut.record(makeEvent(secondsAgo: 1.2))
        sut.record(makeEvent(secondsAgo: 0.5))
        XCTAssertGreaterThanOrEqual(sut.currentComboCount, 3)
    }

    func test_endRoundProducesSummary() {
        sut.record(makeEvent(peakG: 4.0, type: .jab))
        sut.record(makeEvent(peakG: 6.0, type: .jab))
        let summary = sut.endRound()
        XCTAssertEqual(summary.strikeCount, 2)
        XCTAssertEqual(summary.topStrikeType, .jab)
        XCTAssertEqual(summary.avgPowerG, 5.0, accuracy: 0.01)
    }

    func test_fatigueIndexRisesOverRounds() {
        sut.record(makeEvent(peakG: 8.0))
        _ = sut.endRound()
        sut.startRound()
        sut.record(makeEvent(peakG: 4.0))
        _ = sut.endRound()
        XCTAssertGreaterThan(sut.fatigueIndexPct, 0)
    }

    func test_resetClearsAll() {
        sut.record(makeEvent())
        sut.reset()
        XCTAssertEqual(sut.totalStrikes, 0)
        XCTAssertTrue(sut.roundSummaries.isEmpty)
    }
}
