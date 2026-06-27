import SwiftUI

struct RestView: View {
    let manager: WorkoutSessionManager

    var body: some View {
        VStack(spacing: 4) {
            Text("Rest").font(.caption2).foregroundStyle(.secondary)

            Text(timeString(manager.restTimeRemaining))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(.cyan)

            if let r = manager.metrics.roundSummaries.last {
                Divider()
                Text("R\(r.roundNumber): \(r.strikeCount) strikes").font(.caption)
                Text(String(format: "Avg %.1fG · \(r.topStrikeType.displayName)", r.avgPowerG))
                    .font(.caption2).foregroundStyle(.secondary)
            }

            Button("End") { Task { await manager.endSession() } }
                .tint(.red).font(.caption)
        }
        .padding(8)
    }

    private func timeString(_ s: TimeInterval) -> String {
        String(format: "%d:%02d", Int(s) / 60, Int(s) % 60)
    }
}
