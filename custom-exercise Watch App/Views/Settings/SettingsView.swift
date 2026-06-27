import SwiftUI

struct SettingsView: View {
    let settings: AppSettings
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Detection") {
                    Stepper(
                        "Threshold: \(String(format: "%.1f", settings.detectionThresholdG))G",
                        value: Binding(get: { settings.detectionThresholdG },
                                       set: { settings.detectionThresholdG = $0 }),
                        in: 1.0...5.0, step: 0.1
                    )
                }
                Section("Power Zones") {
                    Stepper(
                        "Light max: \(String(format: "%.1f", settings.lightZoneMax))G",
                        value: Binding(get: { settings.lightZoneMax },
                                       set: { settings.lightZoneMax = $0 }),
                        in: 1.0...5.0, step: 0.5
                    )
                    Stepper(
                        "Medium max: \(String(format: "%.1f", settings.mediumZoneMax))G",
                        value: Binding(get: { settings.mediumZoneMax },
                                       set: { settings.mediumZoneMax = $0 }),
                        in: 2.0...10.0, step: 0.5
                    )
                }
                Section("Defaults") {
                    Stepper(
                        "Round: \(Int(settings.roundDurationSeconds / 60))min",
                        value: Binding(get: { settings.roundDurationSeconds },
                                       set: { settings.roundDurationSeconds = $0 }),
                        in: 60...300, step: 60
                    )
                    Stepper(
                        "Rest: \(Int(settings.restDurationSeconds))s",
                        value: Binding(get: { settings.restDurationSeconds },
                                       set: { settings.restDurationSeconds = $0 }),
                        in: 30...120, step: 30
                    )
                    Picker("Stance", selection: Binding(
                        get: { settings.defaultStance },
                        set: { settings.defaultStance = $0 }
                    )) {
                        ForEach(Stance.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                }
                Section("Wrist") {
                    Picker("Override", selection: Binding(
                        get: { settings.wristOverride?.rawValue ?? "auto" },
                        set: { settings.wristOverride = $0 == "auto" ? nil : WristOverride(rawValue: $0) }
                    )) {
                        Text("Auto").tag("auto")
                        Text("Left").tag("left")
                        Text("Right").tag("right")
                    }
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
