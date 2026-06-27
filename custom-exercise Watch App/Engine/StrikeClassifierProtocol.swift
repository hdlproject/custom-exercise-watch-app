protocol StrikeClassifier {
    func classify(_ event: StrikeEvent, stance: Stance) -> StrikeType
}
