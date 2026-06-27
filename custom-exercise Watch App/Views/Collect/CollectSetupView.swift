import SwiftUI

struct CollectSetupView: View {
    let settings: AppSettings
    @State private var manager: CollectSessionManager
    @State private var selectedLabel: StrikeType = .jab
    @State private var phase: CollectPhase = .picking
    @Environment(\.dismiss) var dismiss

    enum CollectPhase { case picking, recording, summary }
    let labels: [StrikeType] = [.jab, .cross, .hook, .uppercut, .kick, .knee, .elbow]

    init(settings: AppSettings) {
        self.settings = settings
        _manager = State(initialValue: CollectSessionManager(settings: settings))
    }

    var body: some View {
        switch phase {
        case .picking:
            NavigationStack {
                List(labels, id: \.self) { label in
                    Button(label.displayName) {
                        selectedLabel = label
                        manager.startRecording(label: label)
                        phase = .recording
                    }
                }
                .navigationTitle("Pick Label")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
        case .recording:
            CollectRecordingView(manager: manager, label: selectedLabel) {
                manager.stopRecording()
                phase = .summary
            }
        case .summary:
            CollectSummaryView(manager: manager,
                               onDone: { dismiss() },
                               onMore: { phase = .picking })
        }
    }
}
