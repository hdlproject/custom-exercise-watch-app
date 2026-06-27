import Foundation

struct SensorSample: Codable {
    let ax: Double
    let ay: Double
    let az: Double
    let gx: Double
    let gy: Double
    let gz: Double
    let timestamp: TimeInterval
}
