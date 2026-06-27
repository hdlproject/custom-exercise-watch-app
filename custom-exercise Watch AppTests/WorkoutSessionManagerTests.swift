import XCTest
@testable import custom_exercise_Watch_App

final class WorkoutSessionManagerTests: XCTestCase {
    func makeSUT() -> WorkoutSessionManager {
        WorkoutSessionManager(
            detector: StrikeDetector(),
            classifier: HeuristicClassifier(),
            metrics: MetricsAggregator(),
            settings: AppSettings(defaults: UserDefaults(suiteName: "test.wsm.\(UUID())")!)
        )
    }

    func test_initialPhase_isIdle() {
        XCTAssertEqual(makeSUT().phase, .idle)
    }

    func test_startSession_movesToRoundPhase() async {
        let sut = makeSUT()
        let config = SessionConfig(roundDuration: 180, restDuration: 60,
                                   discipline: "Boxing", stance: .orthodox)
        await sut.startSession(config: config)
        XCTAssertEqual(sut.phase, .round)
    }

    func test_endSession_movesToSummary() async {
        let sut = makeSUT()
        let config = SessionConfig(roundDuration: 180, restDuration: 60,
                                   discipline: "Boxing", stance: .orthodox)
        await sut.startSession(config: config)
        await sut.endSession()
        XCTAssertEqual(sut.phase, .summary)
    }
}
