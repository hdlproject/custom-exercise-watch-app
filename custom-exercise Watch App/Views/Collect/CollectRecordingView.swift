import SwiftUI

struct CollectRecordingView: View {
    let manager: CollectSessionManager
    let label: StrikeType
    let onStop: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            Text("Recording").font(.caption2).foregroundStyle(.secondary)
            Text(label.displayName).font(.headline).foregroundStyle(.orange)

            Text("\(manager.repCounts[label] ?? 0)")
                .font(.system(size: 48, weight: .bold, design: .rounded))

            Text("reps").font(.caption2).foregroundStyle(.secondary)
            Button("Stop") { onStop() }.tint(.red)
        }
        .padding()
    }
}
