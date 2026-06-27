import SwiftUI

struct ActiveRoundView: View {
    let manager: WorkoutSessionManager

    var body: some View {
        VStack(spacing: 4) {
            Text("Round \(manager.currentRound)")
                .font(.caption2).foregroundStyle(.secondary)

            Text(timeString(manager.roundTimeRemaining))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(manager.roundTimeRemaining < 10 ? .red : .primary)

            Divider()

            HStack {
                VStack(alignment: .leading) {
                    Text("\(manager.metrics.totalStrikes)").font(.title3.bold())
                    Text("hits").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing) {
                    Text(String(format: "%.0f", manager.metrics.strikesPerMinute)).font(.title3.bold())
                    Text("/min").font(.caption2).foregroundStyle(.secondary)
                }
            }

            HStack {
                Text(manager.metrics.lastStrikeType.displayName).font(.caption)
                Spacer()
                Text(manager.metrics.lastPowerZone.rawValue.uppercased())
                    .font(.caption.bold())
                    .foregroundStyle(zoneColor(manager.metrics.lastPowerZone))
            }

            Button("End") { Task { await manager.endSession() } }
                .tint(.red).font(.caption)
        }
        .padding(8)
    }

    private func timeString(_ s: TimeInterval) -> String {
        String(format: "%d:%02d", Int(s) / 60, Int(s) % 60)
    }

    private func zoneColor(_ zone: PowerZone) -> Color {
        switch zone {
        case .light: .blue
        case .medium: .yellow
        case .heavy: .red
        }
    }
}
