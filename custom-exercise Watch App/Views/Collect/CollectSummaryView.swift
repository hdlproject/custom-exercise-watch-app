import SwiftUI

struct CollectSummaryView: View {
    let manager: CollectSessionManager
    let onDone: () -> Void
    let onMore: () -> Void
    @State private var exportStatus = ""

    private let minReps = 200

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("Collection").font(.headline)

                ForEach(manager.repCounts.sorted(by: { $0.key.rawValue < $1.key.rawValue }),
                        id: \.key) { type, count in
                    HStack {
                        Text(type.displayName).font(.caption)
                        Spacer()
                        Text("\(count)")
                            .font(.caption.bold())
                            .foregroundStyle(count >= minReps ? .green : .orange)
                    }
                }

                if !exportStatus.isEmpty {
                    Text(exportStatus).font(.caption2).foregroundStyle(.secondary)
                }

                Button("Add more") { onMore() }.tint(.orange)

                Button("Export to iCloud") {
                    do {
                        try manager.exportToiCloud()
                        exportStatus = "Exported!"
                    } catch {
                        exportStatus = error.localizedDescription
                    }
                }
                .tint(.blue)

                Button("Done") { onDone() }.tint(.green)
            }
            .padding(8)
        }
    }
}
