import SwiftUI
import HealthKit

struct WorkoutSetupView: View {
    let settings: AppSettings
    var prefilledConfig: HKWorkoutConfiguration?
    @State private var roundMinutes = 3
    @State private var restSeconds = 60
    @State private var discipline = "All"
    @State private var stance: Stance = .orthodox
    @State private var manager: WorkoutSessionManager?
    @Environment(\.dismiss) var dismiss

    let disciplines = ["Boxing", "Muay Thai", "Kickboxing", "All"]

    var body: some View {
        if let manager {
            WorkoutActiveView(manager: manager)
        } else {
            setupForm
        }
    }

    private var setupForm: some View {
        NavigationStack {
            Form {
                Picker("Round", selection: $roundMinutes) {
                    Text("2 min").tag(2)
                    Text("3 min").tag(3)
                }
                Picker("Rest", selection: $restSeconds) {
                    Text("30s").tag(30)
                    Text("60s").tag(60)
                }
                Picker("Style", selection: $discipline) {
                    ForEach(disciplines, id: \.self) { Text($0) }
                }
                Picker("Stance", selection: $stance) {
                    ForEach(Stance.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                Button("Start") {
                    let m = WorkoutSessionManager(
                        detector: StrikeDetector(),
                        classifier: HeuristicClassifier(),
                        metrics: MetricsAggregator(),
                        settings: settings
                    )
                    let config = SessionConfig(roundDuration: Double(roundMinutes * 60),
                                               restDuration: Double(restSeconds),
                                               discipline: discipline,
                                               stance: stance)
                    Task { await m.startSession(config: config) }
                    manager = m
                }
                .foregroundStyle(.green)
            }
            .navigationTitle("Setup")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear { applyPrefilledConfig() }
        }
    }

    private func applyPrefilledConfig() {
        guard let config = prefilledConfig else { return }
        discipline = disciplineName(for: config.activityType)
    }

    private func disciplineName(for activityType: HKWorkoutActivityType) -> String {
        switch activityType {
        case .boxing: "Boxing"
        case .kickboxing: "Kickboxing"
        case .martialArts: "Muay Thai"
        default: "All"
        }
    }
}
