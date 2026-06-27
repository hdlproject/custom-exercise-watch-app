enum StrikeType: String, Codable, CaseIterable, Hashable {
    case jab, cross, hook, uppercut, kick, knee, elbow, unknown
    case oppositeHand = "opposite_hand"

    var displayName: String {
        switch self {
        case .jab: "Jab"
        case .cross: "Cross"
        case .hook: "Hook"
        case .uppercut: "Uppercut"
        case .kick: "Kick"
        case .knee: "Knee"
        case .elbow: "Elbow"
        case .unknown: "Strike"
        case .oppositeHand: "Other Hand"
        }
    }
}
