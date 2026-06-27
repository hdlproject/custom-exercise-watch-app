import SwiftData
import Foundation

@Model
final class WorkoutRecord {
    var date: Date
    var discipline: String
    var totalStrikes: Int
    var rounds: Int
    var durationSeconds: Double
    var peakGForce: Double
    var avgGForce: Double
    var fatiguePct: Double
    var strikeTypeCounts: [String: Int]

    init(date: Date, discipline: String, totalStrikes: Int, rounds: Int,
         durationSeconds: Double, peakGForce: Double, avgGForce: Double,
         fatiguePct: Double, strikeTypeCounts: [String: Int]) {
        self.date = date
        self.discipline = discipline
        self.totalStrikes = totalStrikes
        self.rounds = rounds
        self.durationSeconds = durationSeconds
        self.peakGForce = peakGForce
        self.avgGForce = avgGForce
        self.fatiguePct = fatiguePct
        self.strikeTypeCounts = strikeTypeCounts
    }
}
