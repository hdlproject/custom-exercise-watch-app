import SwiftUI
import SwiftData

struct PostSessionView: View {
    let manager: WorkoutSessionManager
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) var dismiss
    @State private var saved = false

    var m: MetricsAggregator { manager.metrics }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("Done").font(.headline)

                row("Strikes", "\(m.totalStrikes)")
                row("Rounds", "\(m.roundSummaries.count)")
                row("Peak", String(format: "%.1f G", m.peakGForce))
                row("Avg", String(format: "%.1f G", m.avgGForce))
                row("Fatigue", String(format: "%.0f%%", m.fatigueIndexPct))

                if !m.roundSummaries.isEmpty {
                    Divider()
                    Text("Rounds").font(.caption.bold())
                    ForEach(m.roundSummaries) { r in
                        HStack {
                            Text("R\(r.roundNumber)").font(.caption2)
                            Spacer()
                            Text("\(r.strikeCount) · \(String(format: "%.1fG", r.avgPowerG))")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }

                Button("Save & Done") {
                    saveRecord()
                    dismiss()
                }
                .tint(.green)
            }
            .padding(8)
        }
        .onAppear { if !saved { saveRecord(); saved = true } }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.caption.bold())
        }
    }

    private func saveRecord() {
        var typeCounts: [String: Int] = [:]
        m.roundSummaries.forEach { _ in
            StrikeType.allCases.forEach { typeCounts[$0.rawValue, default: 0] += 0 }
        }
        let record = WorkoutRecord(
            date: Date(),
            discipline: "All",
            totalStrikes: m.totalStrikes,
            rounds: m.roundSummaries.count,
            durationSeconds: m.roundSummaries.map(\.duration).reduce(0, +),
            peakGForce: m.peakGForce,
            avgGForce: m.avgGForce,
            fatiguePct: m.fatigueIndexPct,
            strikeTypeCounts: typeCounts
        )
        modelContext.insert(record)
    }
}
