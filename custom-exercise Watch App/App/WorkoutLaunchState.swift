import HealthKit
import Observation

@Observable
final class WorkoutLaunchState {
    static let shared = WorkoutLaunchState()
    var pendingConfiguration: HKWorkoutConfiguration?

    private init() {}
}
