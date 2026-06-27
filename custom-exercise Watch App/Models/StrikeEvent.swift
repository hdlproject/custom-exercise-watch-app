import Foundation

struct StrikeEvent: Identifiable, Codable {
    let id: UUID
    let timestamp: Date
    let peakG: Double
    let axisVector: SIMD3<Double>
    let window: [SensorSample]
    let wristSide: WristSide
    var type: StrikeType = .unknown
    var zone: PowerZone

    enum WristSide: String, Codable {
        case left, right
    }

    init(timestamp: Date, peakG: Double, axisVector: SIMD3<Double>,
         window: [SensorSample], wristSide: WristSide) {
        self.id = UUID()
        self.timestamp = timestamp
        self.peakG = peakG
        self.axisVector = axisVector
        self.window = window
        self.wristSide = wristSide
        self.zone = PowerZone(peakG: peakG)
    }
}

extension SIMD3: @retroactive Codable where Scalar == Double {
    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        self.init(try c.decode(Double.self), try c.decode(Double.self), try c.decode(Double.self))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.unkeyedContainer()
        try c.encode(x); try c.encode(y); try c.encode(z)
    }
}
