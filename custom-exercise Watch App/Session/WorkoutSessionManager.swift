import Foundation
import HealthKit
import WatchKit
import Observation

enum SessionPhase: Equatable {
    case idle, round, rest, summary
}

struct SessionConfig {
    let roundDuration: TimeInterval
    let restDuration: TimeInterval
    let discipline: String
    let stance: Stance
}

@Observable
final class WorkoutSessionManager {
    private(set) var phase: SessionPhase = .idle
    private(set) var roundTimeRemaining: TimeInterval = 0
    private(set) var restTimeRemaining: TimeInterval = 0
    private(set) var currentRound: Int = 0
    let metrics: MetricsAggregator

    private let detector: StrikeDetector
    private let classifier: any StrikeClassifier
    private let settings: AppSettings
    private var config: SessionConfig?
    private var roundTimer: Timer?
    private var workoutSession: HKWorkoutSession?
    private var liveBuilder: HKLiveWorkoutBuilder?
    private let healthStore = HKHealthStore()

    init(detector: StrikeDetector, classifier: any StrikeClassifier,
         metrics: MetricsAggregator, settings: AppSettings) {
        self.detector = detector
        self.classifier = classifier
        self.metrics = metrics
        self.settings = settings
    }

    @MainActor
    func startSession(config: SessionConfig) async {
        self.config = config
        metrics.reset()

        let hkConfig = HKWorkoutConfiguration()
        hkConfig.activityType = .boxing
        hkConfig.locationType = .indoor

        do {
            let session = try HKWorkoutSession(healthStore: healthStore, configuration: hkConfig)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore,
                                                         workoutConfiguration: hkConfig)
            workoutSession = session
            liveBuilder = builder
            session.startActivity(with: Date())
            try await builder.beginCollection(at: Date())
        } catch {
            // HealthKit unavailable on simulator — workout continues without HK session
        }

        startRound(config: config)
    }

    @MainActor
    func endSession() async {
        roundTimer?.invalidate()
        roundTimer = nil
        detector.stop()
        _ = metrics.endRound()
        phase = .summary

        guard let session = workoutSession, let builder = liveBuilder else { return }
        do {
            try await builder.endCollection(at: Date())
            try await builder.finishWorkout()
            session.end()
        } catch {}
        workoutSession = nil
        liveBuilder = nil
    }

    @MainActor
    private func startRound(config: SessionConfig) {
        currentRound += 1
        phase = .round
        roundTimeRemaining = config.roundDuration
        metrics.startRound()

        let wristSide: StrikeEvent.WristSide = resolvedWristSide()

        detector.start(threshold: settings.detectionThresholdG, wristSide: wristSide) { [weak self] event in
            guard let self else { return }
            var classified = event
            classified.type = self.classifier.classify(event, stance: config.stance)
            self.metrics.record(classified)
        }

        roundTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            DispatchQueue.main.async {
                self.roundTimeRemaining -= 1
                if self.roundTimeRemaining <= 0 {
                    self.roundTimer?.invalidate()
                    self.detector.stop()
                    _ = self.metrics.endRound()
                    self.startRest(config: config)
                }
            }
        }
    }

    @MainActor
    private func startRest(config: SessionConfig) {
        phase = .rest
        restTimeRemaining = config.restDuration

        roundTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            DispatchQueue.main.async {
                self.restTimeRemaining -= 1
                if self.restTimeRemaining <= 0 {
                    self.roundTimer?.invalidate()
                    self.startRound(config: config)
                }
            }
        }
    }

    private func resolvedWristSide() -> StrikeEvent.WristSide {
        if let override = settings.wristOverride {
            return override == .left ? .left : .right
        }
        return WKInterfaceDevice.current().wristLocation == .left ? .left : .right
    }
}
