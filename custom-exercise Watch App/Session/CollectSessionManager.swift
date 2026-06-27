import Foundation
import WatchKit
import Observation

struct LabeledStrike: Codable {
    let label: String
    let timestamp: TimeInterval
    let peakG: Double
    let window: [SensorSample]
}

@Observable
final class CollectSessionManager {
    private(set) var currentLabel: StrikeType = .jab
    private(set) var repCounts: [StrikeType: Int] = [:]
    private(set) var isRecording = false

    private var collected: [LabeledStrike] = []
    private let detector: StrikeDetector
    private let settings: AppSettings

    init(detector: StrikeDetector = StrikeDetector(), settings: AppSettings = AppSettings()) {
        self.detector = detector
        self.settings = settings
    }

    func startRecording(label: StrikeType) {
        currentLabel = label
        isRecording = true
        let wristSide: StrikeEvent.WristSide =
            WKInterfaceDevice.current().wristLocation == .left ? .left : .right

        detector.start(threshold: settings.detectionThresholdG, wristSide: wristSide) { [weak self] event in
            guard let self else { return }
            let strike = LabeledStrike(label: self.currentLabel.rawValue,
                                       timestamp: event.timestamp.timeIntervalSince1970,
                                       peakG: event.peakG,
                                       window: event.window)
            self.collected.append(strike)
            self.repCounts[self.currentLabel, default: 0] += 1
        }
    }

    func stopRecording() {
        detector.stop()
        isRecording = false
    }

    func exportJSON() throws -> Data {
        try JSONEncoder().encode(collected)
    }

    func exportToiCloud() throws {
        let data = try exportJSON()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HHmm"
        let filename = "strikes_\(formatter.string(from: Date())).json"

        guard let container = FileManager.default.url(forUbiquityContainerIdentifier: nil) else {
            throw CollectError.iCloudUnavailable
        }
        let docsURL = container.appendingPathComponent("Documents", isDirectory: true)
        try FileManager.default.createDirectory(at: docsURL, withIntermediateDirectories: true)
        try data.write(to: docsURL.appendingPathComponent(filename))
    }
}

enum CollectError: LocalizedError {
    case iCloudUnavailable
    var errorDescription: String? { "iCloud not available. Check Settings > Apple ID > iCloud." }
}
