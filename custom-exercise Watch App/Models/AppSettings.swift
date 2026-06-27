import Foundation
import Observation

enum WristOverride: String, Equatable {
    case left, right
}

enum Stance: String, CaseIterable, Hashable {
    case orthodox, southpaw
    var displayName: String { rawValue.capitalized }
}

@Observable
final class AppSettings {
    private let defaults: UserDefaults

    var detectionThresholdG: Double {
        didSet { defaults.set(detectionThresholdG, forKey: "detectionThresholdG") }
    }
    var lightZoneMax: Double {
        didSet { defaults.set(lightZoneMax, forKey: "lightZoneMax") }
    }
    var mediumZoneMax: Double {
        didSet { defaults.set(mediumZoneMax, forKey: "mediumZoneMax") }
    }
    var roundDurationSeconds: Double {
        didSet { defaults.set(roundDurationSeconds, forKey: "roundDurationSeconds") }
    }
    var restDurationSeconds: Double {
        didSet { defaults.set(restDurationSeconds, forKey: "restDurationSeconds") }
    }
    var wristOverride: WristOverride? {
        didSet { defaults.set(wristOverride?.rawValue, forKey: "wristOverride") }
    }
    var defaultStance: Stance {
        didSet { defaults.set(defaultStance.rawValue, forKey: "defaultStance") }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let threshold = defaults.double(forKey: "detectionThresholdG")
        detectionThresholdG = threshold == 0 ? 2.5 : threshold
        let light = defaults.double(forKey: "lightZoneMax")
        lightZoneMax = light == 0 ? 3.0 : light
        let medium = defaults.double(forKey: "mediumZoneMax")
        mediumZoneMax = medium == 0 ? 6.0 : medium
        let round = defaults.double(forKey: "roundDurationSeconds")
        roundDurationSeconds = round == 0 ? 180.0 : round
        let rest = defaults.double(forKey: "restDurationSeconds")
        restDurationSeconds = rest == 0 ? 60.0 : rest
        if let raw = defaults.string(forKey: "wristOverride") {
            wristOverride = WristOverride(rawValue: raw)
        } else {
            wristOverride = nil
        }
        if let raw = defaults.string(forKey: "defaultStance"),
           let stance = Stance(rawValue: raw) {
            defaultStance = stance
        } else {
            defaultStance = .orthodox
        }
    }
}
