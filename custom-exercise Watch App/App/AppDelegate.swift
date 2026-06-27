import WatchKit
import HealthKit

final class AppDelegate: NSObject, WKApplicationDelegate {
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        WorkoutLaunchState.shared.pendingConfiguration = workoutConfiguration
    }
}
