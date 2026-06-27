import Foundation
import Observation

@Observable
final class MetricsAggregator {
    private(set) var totalStrikes: Int = 0
    private(set) var strikesThisRound: Int = 0
    private(set) var strikesPerMinute: Double = 0
    private(set) var lastStrikeType: StrikeType = .unknown
    private(set) var lastPowerZone: PowerZone = .light
    private(set) var peakGForce: Double = 0
    private(set) var avgGForce: Double = 0
    private(set) var currentComboCount: Int = 0
    private(set) var roundSummaries: [RoundSummary] = []
    private(set) var fatigueIndexPct: Double = 0
    var hrZone: Int = 0

    private var allStrikes: [StrikeEvent] = []
    private var roundStrikes: [StrikeEvent] = []
    private var roundStartTime = Date()
    private var currentRound = 0
    private let comboWindow: TimeInterval = 2.0

    func startRound() {
        currentRound += 1
        roundStrikes = []
        roundStartTime = Date()
    }

    func record(_ event: StrikeEvent) {
        allStrikes.append(event)
        roundStrikes.append(event)
        totalStrikes += 1
        strikesThisRound = roundStrikes.count
        lastStrikeType = event.type
        lastPowerZone = event.zone
        if event.peakG > peakGForce { peakGForce = event.peakG }
        avgGForce = allStrikes.map(\.peakG).reduce(0, +) / Double(allStrikes.count)
        updatePace()
        updateCombo()
    }

    func endRound() -> RoundSummary {
        let elapsed = Date().timeIntervalSince(roundStartTime)
        let strikes = roundStrikes
        let avgG = strikes.isEmpty ? 0 : strikes.map(\.peakG).reduce(0, +) / Double(strikes.count)
        let peakG = strikes.map(\.peakG).max() ?? 0
        let pace = elapsed > 0 ? Double(strikes.count) / (elapsed / 60.0) : 0

        let summary = RoundSummary(roundNumber: currentRound, strikeCount: strikes.count,
                                   avgPowerG: avgG, peakPowerG: peakG,
                                   topStrikeType: topType(in: strikes),
                                   duration: elapsed, strikesPerMinute: pace)
        roundSummaries.append(summary)
        strikesThisRound = 0
        updateFatigue()
        return summary
    }

    func reset() {
        totalStrikes = 0; strikesThisRound = 0; strikesPerMinute = 0
        lastStrikeType = .unknown; lastPowerZone = .light
        peakGForce = 0; avgGForce = 0; currentComboCount = 0
        roundSummaries = []; fatigueIndexPct = 0
        allStrikes = []; roundStrikes = []; currentRound = 0; hrZone = 0
    }

    private func updatePace() {
        let cutoff = Date().addingTimeInterval(-60)
        strikesPerMinute = Double(allStrikes.filter { $0.timestamp > cutoff }.count)
    }

    private func updateCombo() {
        let cutoff = Date().addingTimeInterval(-comboWindow)
        let recent = allStrikes.filter { $0.timestamp > cutoff }.count
        currentComboCount = recent >= 3 ? recent : 0
    }

    private func updateFatigue() {
        guard roundSummaries.count >= 2, roundSummaries[0].avgPowerG > 0 else { return }
        let first = roundSummaries[0].avgPowerG
        let last = roundSummaries[roundSummaries.count - 1].avgPowerG
        fatigueIndexPct = max(0, (first - last) / first * 100)
    }

    private func topType(in events: [StrikeEvent]) -> StrikeType {
        var counts: [StrikeType: Int] = [:]
        events.forEach { counts[$0.type, default: 0] += 1 }
        return counts.max(by: { $0.value < $1.value })?.key ?? .unknown
    }
}
