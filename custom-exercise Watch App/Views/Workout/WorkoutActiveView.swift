import SwiftUI

struct WorkoutActiveView: View {
    let manager: WorkoutSessionManager

    var body: some View {
        switch manager.phase {
        case .round:   ActiveRoundView(manager: manager)
        case .rest:    RestView(manager: manager)
        case .summary, .idle: PostSessionView(manager: manager)
        }
    }
}
