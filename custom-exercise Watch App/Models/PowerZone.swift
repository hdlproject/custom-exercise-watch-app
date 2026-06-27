enum PowerZone: String, Codable, Equatable {
    case light, medium, heavy

    init(peakG: Double, lightMax: Double = 3.0, mediumMax: Double = 6.0) {
        if peakG < lightMax { self = .light }
        else if peakG < mediumMax { self = .medium }
        else { self = .heavy }
    }
}
