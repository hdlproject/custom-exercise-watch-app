final class HeuristicClassifier: StrikeClassifier {
    private let kickMinSamples = 20
    private let kickMaxPeakG = 3.5

    func classify(_ event: StrikeEvent, stance: Stance) -> StrikeType {
        if event.window.count >= kickMinSamples && event.peakG < kickMaxPeakG {
            return .kick
        }

        let ax = abs(event.axisVector.x)
        let ay = abs(event.axisVector.y)
        let az = abs(event.axisVector.z)

        if ay > ax && ay > az * 0.6 { return .uppercut }
        if ax > ay && ax > az { return .hook }
        if az >= ax && az >= ay { return forwardStrike(wristSide: event.wristSide, stance: stance) }

        return .unknown
    }

    private func forwardStrike(wristSide: StrikeEvent.WristSide, stance: Stance) -> StrikeType {
        switch (wristSide, stance) {
        case (.left,  .orthodox): return .jab
        case (.right, .orthodox): return .cross
        case (.left,  .southpaw): return .cross
        case (.right, .southpaw): return .jab
        }
    }
}
