import Foundation

struct RoundSummary: Identifiable {
    let id = UUID()
    let roundNumber: Int
    let strikeCount: Int
    let avgPowerG: Double
    let peakPowerG: Double
    let topStrikeType: StrikeType
    let duration: TimeInterval
    let strikesPerMinute: Double
}
