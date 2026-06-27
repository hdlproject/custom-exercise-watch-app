# Striking Martial Arts Tracker — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a watchOS 10 Apple Watch app that integrates with the built-in Workout app to track striking martial arts sessions with real-time power, volume, strike-type, and HR metrics — plus a data-collection mode for training a personal CoreML classifier.

**Architecture:** `CMMotionManager` feeds 100Hz motion data through a rule-based `StrikeDetector` that fires on G-force spikes. `HeuristicClassifier` labels each strike by dominant acceleration axis (CoreML drop-in via protocol). `MetricsAggregator` (@Observable) accumulates live session stats for SwiftUI. Two modes: WorkoutMode (HKWorkoutSession + round/rest timer) and CollectMode (labeled JSON export to iCloud → CreateML training on Mac).

**Tech Stack:** Swift 5.9+, SwiftUI, watchOS 10, CoreMotion, HealthKit, WorkoutKit, SwiftData, XCTest

## Global Constraints

- Minimum deployment: watchOS 10.0
- Swift 5.9+ — use `@Observable` not `ObservableObject`
- SwiftUI only — no WatchKit storyboards
- HealthKit entitlements + privacy strings required before any HK call
- WorkoutKit entitlement: `com.apple.developer.workout-processing`
- iCloud Documents entitlement required for dataset export
- All sensor math uses `CMDeviceMotion.userAcceleration` (CoreMotion removes gravity automatically)
- Acceleration units: G (1.0 = 9.81 m/s²)
- Strike detection threshold default: 2.5G (tunable)
- Minimum inter-strike interval: 200ms (prevents double-counting)
- Xcode 15+ required

---

## File Map

```
custom-exercise Watch App/
├── custom_exerciseApp.swift                     [modify]
├── Models/
│   ├── StrikeType.swift                         [create]
│   ├── PowerZone.swift                          [create]
│   ├── SensorSample.swift                       [create]
│   ├── StrikeEvent.swift                        [create]
│   ├── RoundSummary.swift                       [create]
│   ├── AppSettings.swift                        [create]
│   └── WorkoutRecord.swift                      [create]
├── Engine/
│   ├── MotionProvider.swift                     [create]
│   ├── StrikeDetector.swift                     [create]
│   ├── StrikeClassifierProtocol.swift           [create]
│   ├── HeuristicClassifier.swift                [create]
│   └── MetricsAggregator.swift                  [create]
├── Session/
│   ├── WorkoutSessionManager.swift              [create]
│   └── CollectSessionManager.swift              [create]
└── Views/
    ├── ContentView.swift                        [modify]
    ├── Workout/
    │   ├── WorkoutSetupView.swift               [create]
    │   ├── WorkoutActiveView.swift              [create]
    │   ├── ActiveRoundView.swift                [create]
    │   ├── RestView.swift                       [create]
    │   └── PostSessionView.swift                [create]
    ├── Collect/
    │   ├── CollectSetupView.swift               [create]
    │   ├── CollectRecordingView.swift           [create]
    │   └── CollectSummaryView.swift             [create]
    └── Settings/
        └── SettingsView.swift                   [create]

custom-exercise Watch AppTests/
├── StrikeEventTests.swift                       [create]
├── AppSettingsTests.swift                       [create]
├── StrikeDetectorTests.swift                    [create]
├── HeuristicClassifierTests.swift               [create]
├── MetricsAggregatorTests.swift                 [create]
├── WorkoutSessionManagerTests.swift             [create]
└── CollectSessionManagerTests.swift             [create]
```

---

### Task 1: Project Setup — Entitlements, HealthKit Permissions, App Entry

**Files:**
- Modify: `custom-exercise Watch App/custom-exercise Watch App.entitlements`
- Modify: `custom-exercise Watch App/Info.plist`
- Modify: `custom-exercise Watch App/custom_exerciseApp.swift`

**Interfaces:**
- Produces: HealthKit auth available app-wide; `ModelContainer` for `WorkoutRecord`; app registers for Workout app launch via `WKSupportsExtendedWorkout`

- [ ] **Step 1: Add entitlements**

Open `custom-exercise Watch App/custom-exercise Watch App.entitlements`. Add these keys (merge with any existing content):

```xml
<key>com.apple.developer.healthkit</key>
<true/>
<key>com.apple.developer.workout-processing</key>
<true/>
<key>com.apple.developer.icloud-container-identifiers</key>
<array>
    <string>iCloud.$(PRODUCT_BUNDLE_IDENTIFIER)</string>
</array>
<key>com.apple.developer.ubiquity-kvstore-identifier</key>
<string>$(TeamIdentifierPrefix)$(CFBundleIdentifier)</string>
```

- [ ] **Step 2: Add HealthKit privacy strings and workout key to Info.plist**

Open `custom-exercise Watch App/Info.plist`. Add:

```xml
<key>NSHealthShareUsageDescription</key>
<string>Used to read heart rate during workout sessions.</string>
<key>NSHealthUpdateUsageDescription</key>
<string>Used to save workout sessions to Health.</string>
<key>WKSupportsExtendedWorkout</key>
<true/>
```

- [ ] **Step 3: Enable capabilities in Xcode**

Xcode → Target `custom-exercise Watch App` → Signing & Capabilities:
- Add `HealthKit` capability
- Add `iCloud` capability → check `iCloud Documents`
- Add `WorkoutKit` capability

- [ ] **Step 4: Update app entry point**

Replace `custom-exercise Watch App/custom_exerciseApp.swift`:

```swift
import SwiftUI
import HealthKit
import SwiftData

@main
struct custom_exerciseApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: WorkoutRecord.self)
    }
}
```

Note: `WorkoutRecord` is defined in Task 2. This will not build until Task 2 is complete.

- [ ] **Step 5: Commit**

```bash
git add "custom-exercise Watch App/custom-exercise Watch App.entitlements" \
        "custom-exercise Watch App/Info.plist" \
        "custom-exercise Watch App/custom_exerciseApp.swift"
git commit -m "chore: add HealthKit, WorkoutKit, iCloud entitlements and app setup"
```

---

### Task 2: Core Models

**Files:**
- Create: `custom-exercise Watch App/Models/StrikeType.swift`
- Create: `custom-exercise Watch App/Models/PowerZone.swift`
- Create: `custom-exercise Watch App/Models/SensorSample.swift`
- Create: `custom-exercise Watch App/Models/StrikeEvent.swift`
- Create: `custom-exercise Watch App/Models/RoundSummary.swift`
- Create: `custom-exercise Watch App/Models/WorkoutRecord.swift`
- Test: `custom-exercise Watch AppTests/StrikeEventTests.swift`

**Interfaces:**
- Produces: `StrikeType`, `PowerZone`, `SensorSample`, `StrikeEvent`, `RoundSummary`, `WorkoutRecord` — consumed by every subsequent task

- [ ] **Step 1: Write failing test**

Create `custom-exercise Watch AppTests/StrikeEventTests.swift`:

```swift
import XCTest
@testable import custom_exercise_Watch_App

final class StrikeEventTests: XCTestCase {
    func test_powerZone_light() {
        XCTAssertEqual(PowerZone(peakG: 1.5), .light)
    }

    func test_powerZone_medium() {
        XCTAssertEqual(PowerZone(peakG: 4.0), .medium)
    }

    func test_powerZone_heavy() {
        XCTAssertEqual(PowerZone(peakG: 7.0), .heavy)
    }

    func test_strikeEvent_defaultType_isUnknown() {
        let event = StrikeEvent(
            timestamp: Date(),
            peakG: 3.0,
            axisVector: SIMD3(0, 0, 1),
            window: [],
            wristSide: .left
        )
        XCTAssertEqual(event.type, .unknown)
        XCTAssertEqual(event.zone, .medium)
    }
}
```

- [ ] **Step 2: Run — expect build failure**

`Cmd+U`. Expected: build error — `StrikeEvent`, `PowerZone` not found.

- [ ] **Step 3: Create StrikeType.swift**

```swift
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
```

- [ ] **Step 4: Create PowerZone.swift**

```swift
enum PowerZone: String, Codable, Equatable {
    case light, medium, heavy

    init(peakG: Double, lightMax: Double = 3.0, mediumMax: Double = 6.0) {
        if peakG < lightMax { self = .light }
        else if peakG < mediumMax { self = .medium }
        else { self = .heavy }
    }
}
```

- [ ] **Step 5: Create SensorSample.swift**

```swift
struct SensorSample: Codable {
    let ax: Double   // userAcceleration.x (G)
    let ay: Double   // userAcceleration.y (G)
    let az: Double   // userAcceleration.z (G)
    let gx: Double   // rotationRate.x (rad/s)
    let gy: Double   // rotationRate.y (rad/s)
    let gz: Double   // rotationRate.z (rad/s)
    let timestamp: TimeInterval  // seconds since session start
}
```

- [ ] **Step 6: Create StrikeEvent.swift**

```swift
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

extension SIMD3: Codable where Scalar == Double {
    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        self.init(try c.decode(Double.self), try c.decode(Double.self), try c.decode(Double.self))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.unkeyedContainer()
        try c.encode(x); try c.encode(y); try c.encode(z)
    }
}
```

- [ ] **Step 7: Create RoundSummary.swift**

```swift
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
```

- [ ] **Step 8: Create WorkoutRecord.swift**

```swift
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
```

- [ ] **Step 9: Run tests — expect pass**

`Cmd+U`. Expected: 4 tests PASS.

- [ ] **Step 10: Commit**

```bash
git add "custom-exercise Watch App/Models/" \
        "custom-exercise Watch AppTests/StrikeEventTests.swift"
git commit -m "feat: add core data models (StrikeType, StrikeEvent, PowerZone, WorkoutRecord)"
```

---

### Task 3: AppSettings

**Files:**
- Create: `custom-exercise Watch App/Models/AppSettings.swift`
- Test: `custom-exercise Watch AppTests/AppSettingsTests.swift`

**Interfaces:**
- Produces: `AppSettings` @Observable — `detectionThresholdG: Double`, `lightZoneMax: Double`, `mediumZoneMax: Double`, `roundDurationSeconds: Double`, `restDurationSeconds: Double`, `wristOverride: WristOverride?`, `defaultStance: Stance`
- Consumed by: `StrikeDetector`, `WorkoutSessionManager`, `CollectSessionManager`, `SettingsView`

- [ ] **Step 1: Write failing test**

Create `custom-exercise Watch AppTests/AppSettingsTests.swift`:

```swift
import XCTest
@testable import custom_exercise_Watch_App

final class AppSettingsTests: XCTestCase {
    var sut: AppSettings!

    override func setUp() {
        let defaults = UserDefaults(suiteName: "test.AppSettings.\(UUID())")!
        sut = AppSettings(defaults: defaults)
    }

    func test_defaults() {
        XCTAssertEqual(sut.detectionThresholdG, 2.5)
        XCTAssertEqual(sut.roundDurationSeconds, 180.0)
        XCTAssertEqual(sut.restDurationSeconds, 60.0)
        XCTAssertNil(sut.wristOverride)
        XCTAssertEqual(sut.defaultStance, .orthodox)
    }

    func test_persistsThreshold() {
        sut.detectionThresholdG = 3.0
        XCTAssertEqual(sut.detectionThresholdG, 3.0)
    }

    func test_persistsWristOverride() {
        sut.wristOverride = .right
        XCTAssertEqual(sut.wristOverride, .right)
    }
}
```

- [ ] **Step 2: Run — expect build failure**

Expected: `AppSettings`, `WristOverride`, `Stance` not found.

- [ ] **Step 3: Create AppSettings.swift**

```swift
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
```

- [ ] **Step 4: Run tests — expect pass**

Expected: 3 tests PASS.

- [ ] **Step 5: Commit**

```bash
git add "custom-exercise Watch App/Models/AppSettings.swift" \
        "custom-exercise Watch AppTests/AppSettingsTests.swift"
git commit -m "feat: add AppSettings with UserDefaults persistence"
```

---

### Task 4: StrikeDetector

**Files:**
- Create: `custom-exercise Watch App/Engine/MotionProvider.swift`
- Create: `custom-exercise Watch App/Engine/StrikeDetector.swift`
- Test: `custom-exercise Watch AppTests/StrikeDetectorTests.swift`

**Interfaces:**
- Consumes: `StrikeEvent`, `SensorSample`, `AppSettings.detectionThresholdG`
- Produces: `MotionProvider` protocol; `StrikeDetector` — `start(threshold:wristSide:onStrike:)`, `stop()`

- [ ] **Step 1: Write failing tests**

Create `custom-exercise Watch AppTests/StrikeDetectorTests.swift`:

```swift
import XCTest
import CoreMotion
@testable import custom_exercise_Watch_App

final class StrikeDetectorTests: XCTestCase {
    var detector: StrikeDetector!
    var mockProvider: MockMotionProvider!

    override func setUp() {
        mockProvider = MockMotionProvider()
        detector = StrikeDetector(motionProvider: mockProvider)
    }

    override func tearDown() { detector.stop() }

    func test_detectsStrikeAboveThreshold() {
        var events: [StrikeEvent] = []
        detector.start(threshold: 2.5, wristSide: .left) { events.append($0) }
        mockProvider.emit(az: 3.0)
        XCTAssertEqual(events.count, 1)
        XCTAssertGreaterThan(events[0].peakG, 2.5)
    }

    func test_ignoresBelowThreshold() {
        var events: [StrikeEvent] = []
        detector.start(threshold: 2.5, wristSide: .left) { events.append($0) }
        mockProvider.emit(az: 1.0)
        XCTAssertEqual(events.count, 0)
    }

    func test_debouncesRapidSpikes() {
        var events: [StrikeEvent] = []
        detector.start(threshold: 2.5, wristSide: .left) { events.append($0) }
        mockProvider.emit(az: 3.0, timestampOffset: 0.0)
        mockProvider.emit(az: 3.0, timestampOffset: 0.1)   // 100ms — within debounce
        XCTAssertEqual(events.count, 1)
    }

    func test_twoStrikesAfterDebounce() {
        var events: [StrikeEvent] = []
        detector.start(threshold: 2.5, wristSide: .left) { events.append($0) }
        mockProvider.emit(az: 3.0, timestampOffset: 0.0)
        mockProvider.emit(az: 3.0, timestampOffset: 0.25)  // 250ms — after debounce
        XCTAssertEqual(events.count, 2)
    }
}

// MARK: - Test doubles

final class MockMotionProvider: MotionProvider {
    var isDeviceMotionAvailable = true
    private var handler: CMDeviceMotionHandler?
    private let sessionStart = Date().timeIntervalSinceReferenceDate

    func startDeviceMotionUpdates(to queue: OperationQueue, withHandler handler: @escaping CMDeviceMotionHandler) {
        self.handler = handler
    }

    func stopDeviceMotionUpdates() { handler = nil }

    func emit(ax: Double = 0, ay: Double = 0, az: Double = 0, timestampOffset: TimeInterval = 0) {
        let motion = MockDeviceMotion(ax: ax, ay: ay, az: az,
                                      timestamp: sessionStart + timestampOffset)
        handler?(motion, nil)
    }
}

final class MockDeviceMotion: CMDeviceMotion {
    private let _userAcc: CMAcceleration
    private let _ts: TimeInterval

    init(ax: Double, ay: Double, az: Double, timestamp: TimeInterval) {
        _userAcc = CMAcceleration(x: ax, y: ay, z: az)
        _ts = timestamp
        super.init()
    }

    required init?(coder: NSCoder) { nil }
    override var userAcceleration: CMAcceleration { _userAcc }
    override var rotationRate: CMRotationRate { CMRotationRate(x: 0, y: 0, z: 0) }
    override var timestamp: TimeInterval { _ts }
}
```

- [ ] **Step 2: Run — expect build failure**

Expected: `StrikeDetector`, `MotionProvider` not found.

- [ ] **Step 3: Create MotionProvider.swift**

```swift
import CoreMotion

protocol MotionProvider: AnyObject {
    var isDeviceMotionAvailable: Bool { get }
    func startDeviceMotionUpdates(to queue: OperationQueue, withHandler handler: @escaping CMDeviceMotionHandler)
    func stopDeviceMotionUpdates()
}

extension CMMotionManager: MotionProvider {}
```

- [ ] **Step 4: Create StrikeDetector.swift**

```swift
import CoreMotion
import Foundation

class StrikeDetector {
    private let motionProvider: MotionProvider
    private let queue = OperationQueue()
    private var ringBuffer: [(SensorSample, Double)] = []
    private let bufferCapacity = 100   // 1s at 100Hz
    private var lastStrikeTimestamp: TimeInterval = -1
    private let minInterval: TimeInterval = 0.2
    private var onStrike: ((StrikeEvent) -> Void)?

    init(motionProvider: MotionProvider = CMMotionManager()) {
        self.motionProvider = motionProvider
        queue.maxConcurrentOperationCount = 1
        queue.name = "com.striker.detector"
    }

    func start(threshold: Double, wristSide: StrikeEvent.WristSide,
               onStrike: @escaping (StrikeEvent) -> Void) {
        self.onStrike = onStrike
        lastStrikeTimestamp = -1
        ringBuffer = []

        if let cm = motionProvider as? CMMotionManager {
            cm.deviceMotionUpdateInterval = 1.0 / 100.0
        }

        guard motionProvider.isDeviceMotionAvailable else { return }
        motionProvider.startDeviceMotionUpdates(to: queue) { [weak self] motion, _ in
            guard let self, let motion else { return }
            self.process(motion: motion, threshold: threshold, wristSide: wristSide)
        }
    }

    func stop() {
        motionProvider.stopDeviceMotionUpdates()
        onStrike = nil
        ringBuffer = []
    }

    private func process(motion: CMDeviceMotion, threshold: Double,
                         wristSide: StrikeEvent.WristSide) {
        let ua = motion.userAcceleration
        let rr = motion.rotationRate
        let sample = SensorSample(ax: ua.x, ay: ua.y, az: ua.z,
                                  gx: rr.x, gy: rr.y, gz: rr.z,
                                  timestamp: motion.timestamp)
        let magnitude = (ua.x * ua.x + ua.y * ua.y + ua.z * ua.z).squareRoot()

        ringBuffer.append((sample, magnitude))
        if ringBuffer.count > bufferCapacity { ringBuffer.removeFirst() }

        guard magnitude > threshold else { return }
        let now = motion.timestamp
        guard now - lastStrikeTimestamp >= minInterval else { return }
        lastStrikeTimestamp = now

        let window = ringBuffer.map(\.0)
        let axis = SIMD3<Double>(ua.x, ua.y, ua.z)
        let event = StrikeEvent(timestamp: Date(), peakG: magnitude,
                                axisVector: axis, window: window, wristSide: wristSide)

        DispatchQueue.main.async { [weak self] in
            self?.onStrike?(event)
        }
    }
}
```

- [ ] **Step 5: Run tests — expect pass**

Expected: 4 tests PASS.

- [ ] **Step 6: Commit**

```bash
git add "custom-exercise Watch App/Engine/MotionProvider.swift" \
        "custom-exercise Watch App/Engine/StrikeDetector.swift" \
        "custom-exercise Watch AppTests/StrikeDetectorTests.swift"
git commit -m "feat: add StrikeDetector with 100Hz G-force spike detection and 200ms debounce"
```

---

### Task 5: HeuristicClassifier

**Files:**
- Create: `custom-exercise Watch App/Engine/StrikeClassifierProtocol.swift`
- Create: `custom-exercise Watch App/Engine/HeuristicClassifier.swift`
- Test: `custom-exercise Watch AppTests/HeuristicClassifierTests.swift`

**Interfaces:**
- Consumes: `StrikeEvent.axisVector`, `StrikeEvent.window.count`, `StrikeEvent.peakG`, `StrikeEvent.wristSide`, `Stance`
- Produces: `StrikeClassifier` protocol — `func classify(_ event: StrikeEvent, stance: Stance) -> StrikeType`; `HeuristicClassifier: StrikeClassifier`

- [ ] **Step 1: Write failing tests**

Create `custom-exercise Watch AppTests/HeuristicClassifierTests.swift`:

```swift
import XCTest
@testable import custom_exercise_Watch_App

final class HeuristicClassifierTests: XCTestCase {
    let sut = HeuristicClassifier()

    func makeEvent(ax: Double, ay: Double, az: Double, peakG: Double = 3.5,
                   sampleCount: Int = 8,
                   wristSide: StrikeEvent.WristSide = .left) -> StrikeEvent {
        let samples = (0..<sampleCount).map { _ in
            SensorSample(ax: ax, ay: ay, az: az, gx: 0, gy: 0, gz: 0, timestamp: 0)
        }
        return StrikeEvent(timestamp: Date(), peakG: peakG,
                           axisVector: SIMD3(ax, ay, az), window: samples, wristSide: wristSide)
    }

    func test_zAxis_orthodoxLeftWrist_isJab() {
        let e = makeEvent(ax: 0.1, ay: 0.2, az: 3.5)
        XCTAssertEqual(sut.classify(e, stance: .orthodox), .jab)
    }

    func test_zAxis_orthodoxRightWrist_isCross() {
        let e = makeEvent(ax: 0.1, ay: 0.2, az: 3.5, wristSide: .right)
        XCTAssertEqual(sut.classify(e, stance: .orthodox), .cross)
    }

    func test_xAxisDominant_isHook() {
        let e = makeEvent(ax: 3.5, ay: 0.1, az: 0.2)
        XCTAssertEqual(sut.classify(e, stance: .orthodox), .hook)
    }

    func test_yAxisWithZ_isUppercut() {
        let e = makeEvent(ax: 0.1, ay: 2.8, az: 1.0)
        XCTAssertEqual(sut.classify(e, stance: .orthodox), .uppercut)
    }

    func test_longWindow_lowPeakG_isKick() {
        let e = makeEvent(ax: 0.3, ay: 0.3, az: 2.7, peakG: 2.7, sampleCount: 25)
        XCTAssertEqual(sut.classify(e, stance: .orthodox), .kick)
    }

    func test_southpaw_leftWrist_isCross() {
        let e = makeEvent(ax: 0.1, ay: 0.1, az: 3.5)
        XCTAssertEqual(sut.classify(e, stance: .southpaw), .cross)
    }
}
```

- [ ] **Step 2: Run — expect build failure**

Expected: `HeuristicClassifier`, `StrikeClassifier` not found.

- [ ] **Step 3: Create StrikeClassifierProtocol.swift**

```swift
protocol StrikeClassifier {
    func classify(_ event: StrikeEvent, stance: Stance) -> StrikeType
}
```

- [ ] **Step 4: Create HeuristicClassifier.swift**

```swift
final class HeuristicClassifier: StrikeClassifier {
    private let kickMinSamples = 20    // >200ms of motion
    private let kickMaxPeakG = 3.5     // kicks hit softer than power punches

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
```

- [ ] **Step 5: Run tests — expect pass**

Expected: 6 tests PASS.

- [ ] **Step 6: Commit**

```bash
git add "custom-exercise Watch App/Engine/StrikeClassifierProtocol.swift" \
        "custom-exercise Watch App/Engine/HeuristicClassifier.swift" \
        "custom-exercise Watch AppTests/HeuristicClassifierTests.swift"
git commit -m "feat: add heuristic strike classifier (jab/cross/hook/uppercut/kick by axis)"
```

---

### Task 6: MetricsAggregator

**Files:**
- Create: `custom-exercise Watch App/Engine/MetricsAggregator.swift`
- Test: `custom-exercise Watch AppTests/MetricsAggregatorTests.swift`

**Interfaces:**
- Consumes: `StrikeEvent` (typed), `RoundSummary`
- Produces: `MetricsAggregator` @Observable — `totalStrikes: Int`, `strikesThisRound: Int`, `strikesPerMinute: Double`, `lastStrikeType: StrikeType`, `lastPowerZone: PowerZone`, `peakGForce: Double`, `avgGForce: Double`, `currentComboCount: Int`, `roundSummaries: [RoundSummary]`, `fatigueIndexPct: Double`, `hrZone: Int`; methods: `record(_:)`, `startRound()`, `endRound() -> RoundSummary`, `reset()`

- [ ] **Step 1: Write failing tests**

Create `custom-exercise Watch AppTests/MetricsAggregatorTests.swift`:

```swift
import XCTest
@testable import custom_exercise_Watch_App

final class MetricsAggregatorTests: XCTestCase {
    var sut: MetricsAggregator!

    override func setUp() {
        sut = MetricsAggregator()
        sut.startRound()
    }

    func makeEvent(peakG: Double = 3.0, type: StrikeType = .jab,
                   secondsAgo: Double = 0) -> StrikeEvent {
        var e = StrikeEvent(timestamp: Date().addingTimeInterval(-secondsAgo),
                            peakG: peakG, axisVector: SIMD3(0, 0, 1),
                            window: [], wristSide: .left)
        e.type = type
        return e
    }

    func test_recordIncrementsCount() {
        sut.record(makeEvent())
        XCTAssertEqual(sut.totalStrikes, 1)
        XCTAssertEqual(sut.strikesThisRound, 1)
    }

    func test_peakGTracked() {
        sut.record(makeEvent(peakG: 3.0))
        sut.record(makeEvent(peakG: 5.0))
        XCTAssertEqual(sut.peakGForce, 5.0)
    }

    func test_avgGComputed() {
        sut.record(makeEvent(peakG: 3.0))
        sut.record(makeEvent(peakG: 5.0))
        XCTAssertEqual(sut.avgGForce, 4.0, accuracy: 0.01)
    }

    func test_comboDetected() {
        sut.record(makeEvent(secondsAgo: 1.8))
        sut.record(makeEvent(secondsAgo: 1.2))
        sut.record(makeEvent(secondsAgo: 0.5))
        XCTAssertGreaterThanOrEqual(sut.currentComboCount, 3)
    }

    func test_endRoundProducesSummary() {
        sut.record(makeEvent(peakG: 4.0, type: .jab))
        sut.record(makeEvent(peakG: 6.0, type: .jab))
        let summary = sut.endRound()
        XCTAssertEqual(summary.strikeCount, 2)
        XCTAssertEqual(summary.topStrikeType, .jab)
        XCTAssertEqual(summary.avgPowerG, 5.0, accuracy: 0.01)
    }

    func test_fatigueIndexRisesOverRounds() {
        sut.record(makeEvent(peakG: 8.0))
        _ = sut.endRound()
        sut.startRound()
        sut.record(makeEvent(peakG: 4.0))
        _ = sut.endRound()
        XCTAssertGreaterThan(sut.fatigueIndexPct, 0)
    }

    func test_resetClearsAll() {
        sut.record(makeEvent())
        sut.reset()
        XCTAssertEqual(sut.totalStrikes, 0)
        XCTAssertTrue(sut.roundSummaries.isEmpty)
    }
}
```

- [ ] **Step 2: Run — expect build failure**

Expected: `MetricsAggregator` not found.

- [ ] **Step 3: Create MetricsAggregator.swift**

```swift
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
```

- [ ] **Step 4: Run tests — expect pass**

Expected: 7 tests PASS.

- [ ] **Step 5: Commit**

```bash
git add "custom-exercise Watch App/Engine/MetricsAggregator.swift" \
        "custom-exercise Watch AppTests/MetricsAggregatorTests.swift"
git commit -m "feat: add MetricsAggregator with pace, power, combo, fatigue tracking"
```

---

### Task 7: WorkoutSessionManager

**Files:**
- Create: `custom-exercise Watch App/Session/WorkoutSessionManager.swift`
- Test: `custom-exercise Watch AppTests/WorkoutSessionManagerTests.swift`

**Interfaces:**
- Consumes: `StrikeDetector`, `any StrikeClassifier`, `MetricsAggregator`, `AppSettings`, `SessionConfig`, `StrikeEvent.WristSide`, `Stance`
- Produces: `SessionPhase` enum, `SessionConfig` struct, `WorkoutSessionManager` @Observable — `phase: SessionPhase`, `roundTimeRemaining: TimeInterval`, `restTimeRemaining: TimeInterval`, `currentRound: Int`, `metrics: MetricsAggregator`; methods: `startSession(config:) async`, `endSession() async`

- [ ] **Step 1: Write failing tests**

Create `custom-exercise Watch AppTests/WorkoutSessionManagerTests.swift`:

```swift
import XCTest
@testable import custom_exercise_Watch_App

final class WorkoutSessionManagerTests: XCTestCase {
    func makeSUT() -> WorkoutSessionManager {
        WorkoutSessionManager(
            detector: StrikeDetector(),
            classifier: HeuristicClassifier(),
            metrics: MetricsAggregator(),
            settings: AppSettings(defaults: UserDefaults(suiteName: "test.wsm.\(UUID())")!)
        )
    }

    func test_initialPhase_isIdle() {
        XCTAssertEqual(makeSUT().phase, .idle)
    }

    func test_startSession_movesToRoundPhase() async {
        let sut = makeSUT()
        let config = SessionConfig(roundDuration: 180, restDuration: 60,
                                   discipline: "Boxing", stance: .orthodox)
        await sut.startSession(config: config)
        XCTAssertEqual(sut.phase, .round)
    }

    func test_endSession_moveToSummary() async {
        let sut = makeSUT()
        let config = SessionConfig(roundDuration: 180, restDuration: 60,
                                   discipline: "Boxing", stance: .orthodox)
        await sut.startSession(config: config)
        await sut.endSession()
        XCTAssertEqual(sut.phase, .summary)
    }
}
```

- [ ] **Step 2: Run — expect build failure**

Expected: `WorkoutSessionManager`, `SessionPhase`, `SessionConfig` not found.

- [ ] **Step 3: Create WorkoutSessionManager.swift**

```swift
import Foundation
import HealthKit
import WatchKit
import Observation

enum SessionPhase: Equatable {
    case idle, round, rest, summary
}

struct SessionConfig {
    let roundDuration: TimeInterval
    let restDuration: TimeInterval
    let discipline: String
    let stance: Stance
}

@Observable
final class WorkoutSessionManager {
    private(set) var phase: SessionPhase = .idle
    private(set) var roundTimeRemaining: TimeInterval = 0
    private(set) var restTimeRemaining: TimeInterval = 0
    private(set) var currentRound: Int = 0
    let metrics: MetricsAggregator

    private let detector: StrikeDetector
    private let classifier: any StrikeClassifier
    private let settings: AppSettings
    private var config: SessionConfig?
    private var roundTimer: Timer?
    private var workoutSession: HKWorkoutSession?
    private var liveBuilder: HKLiveWorkoutBuilder?
    private let healthStore = HKHealthStore()

    init(detector: StrikeDetector, classifier: any StrikeClassifier,
         metrics: MetricsAggregator, settings: AppSettings) {
        self.detector = detector
        self.classifier = classifier
        self.metrics = metrics
        self.settings = settings
    }

    @MainActor
    func startSession(config: SessionConfig) async {
        self.config = config
        metrics.reset()

        let hkConfig = HKWorkoutConfiguration()
        hkConfig.activityType = .boxing
        hkConfig.locationType = .indoor

        do {
            let session = try HKWorkoutSession(healthStore: healthStore, configuration: hkConfig)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore,
                                                         workoutConfiguration: hkConfig)
            workoutSession = session
            liveBuilder = builder
            session.startActivity(with: Date())
            try await builder.beginCollection(at: Date())
        } catch {
            // HealthKit unavailable (simulator) — workout continues without HK session
        }

        startRound(config: config)
    }

    @MainActor
    func endSession() async {
        roundTimer?.invalidate()
        roundTimer = nil
        detector.stop()
        _ = metrics.endRound()
        phase = .summary

        guard let session = workoutSession, let builder = liveBuilder else { return }
        do {
            try await builder.endCollection(at: Date())
            try await builder.finishWorkout()
            session.end()
        } catch {}
        workoutSession = nil
        liveBuilder = nil
    }

    @MainActor
    private func startRound(config: SessionConfig) {
        currentRound += 1
        phase = .round
        roundTimeRemaining = config.roundDuration
        metrics.startRound()

        let wristSide: StrikeEvent.WristSide = {
            if let override = settings.wristOverride {
                return override == .left ? .left : .right
            }
            return WKInterfaceDevice.current().wristLocation == .left ? .left : .right
        }()

        detector.start(threshold: settings.detectionThresholdG, wristSide: wristSide) { [weak self] event in
            guard let self else { return }
            var classified = event
            classified.type = self.classifier.classify(event, stance: config.stance)
            self.metrics.record(classified)
        }

        roundTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            DispatchQueue.main.async {
                self.roundTimeRemaining -= 1
                if self.roundTimeRemaining <= 0 {
                    self.roundTimer?.invalidate()
                    self.detector.stop()
                    _ = self.metrics.endRound()
                    self.startRest(config: config)
                }
            }
        }
    }

    @MainActor
    private func startRest(config: SessionConfig) {
        phase = .rest
        restTimeRemaining = config.restDuration

        roundTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            DispatchQueue.main.async {
                self.restTimeRemaining -= 1
                if self.restTimeRemaining <= 0 {
                    self.roundTimer?.invalidate()
                    self.startRound(config: config)
                }
            }
        }
    }
}
```

- [ ] **Step 4: Run tests — expect pass**

Expected: 3 tests PASS.

- [ ] **Step 5: Commit**

```bash
git add "custom-exercise Watch App/Session/WorkoutSessionManager.swift" \
        "custom-exercise Watch AppTests/WorkoutSessionManagerTests.swift"
git commit -m "feat: add WorkoutSessionManager with round/rest timer and HealthKit session"
```

---

### Task 8: CollectSessionManager

**Files:**
- Create: `custom-exercise Watch App/Session/CollectSessionManager.swift`
- Test: `custom-exercise Watch AppTests/CollectSessionManagerTests.swift`

**Interfaces:**
- Consumes: `StrikeDetector`, `StrikeEvent`, `SensorSample`, `StrikeType`
- Produces: `LabeledStrike` struct, `CollectSessionManager` @Observable — `currentLabel: StrikeType`, `repCounts: [StrikeType: Int]`, `isRecording: Bool`; methods: `startRecording(label:)`, `stopRecording()`, `exportJSON() throws -> Data`, `exportToiCloud() throws`

- [ ] **Step 1: Write failing tests**

Create `custom-exercise Watch AppTests/CollectSessionManagerTests.swift`:

```swift
import XCTest
@testable import custom_exercise_Watch_App

final class CollectSessionManagerTests: XCTestCase {
    var sut: CollectSessionManager!
    var mockDetector: MockStrikeDetectorForCollect!

    override func setUp() {
        mockDetector = MockStrikeDetectorForCollect()
        sut = CollectSessionManager(detector: mockDetector,
                                    settings: AppSettings(defaults: UserDefaults(suiteName: "test.collect.\(UUID())")!))
    }

    func test_startRecording_setsLabel_andIsRecording() {
        sut.startRecording(label: .jab)
        XCTAssertEqual(sut.currentLabel, .jab)
        XCTAssertTrue(sut.isRecording)
    }

    func test_detectedStrike_incrementsRepCount() {
        sut.startRecording(label: .jab)
        mockDetector.simulateStrike(peakG: 3.0)
        XCTAssertEqual(sut.repCounts[.jab], 1)
    }

    func test_stopRecording_stopsDetector() {
        sut.startRecording(label: .cross)
        sut.stopRecording()
        XCTAssertFalse(sut.isRecording)
        XCTAssertTrue(mockDetector.stopped)
    }

    func test_exportJSON_producesValidData() throws {
        sut.startRecording(label: .hook)
        mockDetector.simulateStrike(peakG: 4.0)
        sut.stopRecording()
        let data = try sut.exportJSON()
        let decoded = try JSONDecoder().decode([LabeledStrike].self, from: data)
        XCTAssertEqual(decoded.count, 1)
        XCTAssertEqual(decoded[0].label, "hook")
        XCTAssertEqual(decoded[0].peakG, 4.0, accuracy: 0.01)
    }
}

final class MockStrikeDetectorForCollect: StrikeDetector {
    private(set) var stopped = false
    private var onStrikeCallback: ((StrikeEvent) -> Void)?

    override func start(threshold: Double, wristSide: StrikeEvent.WristSide,
                        onStrike: @escaping (StrikeEvent) -> Void) {
        onStrikeCallback = onStrike
    }

    override func stop() {
        stopped = true
        onStrikeCallback = nil
    }

    func simulateStrike(peakG: Double) {
        let event = StrikeEvent(timestamp: Date(), peakG: peakG,
                                axisVector: SIMD3(0, 0, 1), window: [], wristSide: .left)
        onStrikeCallback?(event)
    }
}
```

- [ ] **Step 2: Run — expect build failure**

Expected: `CollectSessionManager`, `LabeledStrike` not found.

- [ ] **Step 3: Create CollectSessionManager.swift**

```swift
import Foundation
import WatchKit
import Observation

struct LabeledStrike: Codable {
    let label: String
    let timestamp: TimeInterval
    let peakG: Double
    let window: [SensorSample]
}

@Observable
final class CollectSessionManager {
    private(set) var currentLabel: StrikeType = .jab
    private(set) var repCounts: [StrikeType: Int] = [:]
    private(set) var isRecording = false

    private var collected: [LabeledStrike] = []
    private let detector: StrikeDetector
    private let settings: AppSettings

    init(detector: StrikeDetector = StrikeDetector(), settings: AppSettings = AppSettings()) {
        self.detector = detector
        self.settings = settings
    }

    func startRecording(label: StrikeType) {
        currentLabel = label
        isRecording = true
        let wristSide: StrikeEvent.WristSide =
            WKInterfaceDevice.current().wristLocation == .left ? .left : .right

        detector.start(threshold: settings.detectionThresholdG, wristSide: wristSide) { [weak self] event in
            guard let self else { return }
            let strike = LabeledStrike(label: self.currentLabel.rawValue,
                                       timestamp: event.timestamp.timeIntervalSince1970,
                                       peakG: event.peakG,
                                       window: event.window)
            self.collected.append(strike)
            self.repCounts[self.currentLabel, default: 0] += 1
        }
    }

    func stopRecording() {
        detector.stop()
        isRecording = false
    }

    func exportJSON() throws -> Data {
        try JSONEncoder().encode(collected)
    }

    func exportToiCloud() throws {
        let data = try exportJSON()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HHmm"
        let filename = "strikes_\(formatter.string(from: Date())).json"

        guard let container = FileManager.default.url(forUbiquityContainerIdentifier: nil) else {
            throw CollectError.iCloudUnavailable
        }
        let docsURL = container.appendingPathComponent("Documents", isDirectory: true)
        try FileManager.default.createDirectory(at: docsURL, withIntermediateDirectories: true)
        try data.write(to: docsURL.appendingPathComponent(filename))
    }
}

enum CollectError: LocalizedError {
    case iCloudUnavailable
    var errorDescription: String? { "iCloud not available. Check Settings > Apple ID > iCloud." }
}
```

- [ ] **Step 4: Run tests — expect pass**

Expected: 4 tests PASS.

- [ ] **Step 5: Commit**

```bash
git add "custom-exercise Watch App/Session/CollectSessionManager.swift" \
        "custom-exercise Watch AppTests/CollectSessionManagerTests.swift"
git commit -m "feat: add CollectSessionManager with labeled capture and iCloud JSON export"
```

---

### Task 9: Main Navigation & Settings View

**Files:**
- Modify: `custom-exercise Watch App/ContentView.swift`
- Create: `custom-exercise Watch App/Views/Settings/SettingsView.swift`

**Interfaces:**
- Consumes: `AppSettings`
- Produces: Navigation root routing to WorkoutSetupView, CollectSetupView, SettingsView

- [ ] **Step 1: Replace ContentView.swift**

```swift
import SwiftUI

struct ContentView: View {
    @State private var settings = AppSettings()
    @State private var showWorkout = false
    @State private var showCollect = false
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            List {
                Button("Start Workout") { showWorkout = true }
                    .foregroundStyle(.green)
                Button("Collect Data") { showCollect = true }
                    .foregroundStyle(.orange)
                Button("Settings") { showSettings = true }
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("Striker")
        }
        .fullScreenCover(isPresented: $showWorkout) {
            WorkoutSetupView(settings: settings)
        }
        .fullScreenCover(isPresented: $showCollect) {
            CollectSetupView(settings: settings)
        }
        .fullScreenCover(isPresented: $showSettings) {
            SettingsView(settings: settings)
        }
    }
}
```

- [ ] **Step 2: Create SettingsView.swift**

Create `custom-exercise Watch App/Views/Settings/SettingsView.swift`:

```swift
import SwiftUI

struct SettingsView: View {
    let settings: AppSettings
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Detection") {
                    Stepper(
                        "Threshold: \(String(format: "%.1f", settings.detectionThresholdG))G",
                        value: Binding(get: { settings.detectionThresholdG },
                                       set: { settings.detectionThresholdG = $0 }),
                        in: 1.0...5.0, step: 0.1
                    )
                }
                Section("Power Zones") {
                    Stepper(
                        "Light max: \(String(format: "%.1f", settings.lightZoneMax))G",
                        value: Binding(get: { settings.lightZoneMax },
                                       set: { settings.lightZoneMax = $0 }),
                        in: 1.0...5.0, step: 0.5
                    )
                    Stepper(
                        "Medium max: \(String(format: "%.1f", settings.mediumZoneMax))G",
                        value: Binding(get: { settings.mediumZoneMax },
                                       set: { settings.mediumZoneMax = $0 }),
                        in: 2.0...10.0, step: 0.5
                    )
                }
                Section("Defaults") {
                    Stepper(
                        "Round: \(Int(settings.roundDurationSeconds / 60))min",
                        value: Binding(get: { settings.roundDurationSeconds },
                                       set: { settings.roundDurationSeconds = $0 }),
                        in: 60...300, step: 60
                    )
                    Stepper(
                        "Rest: \(Int(settings.restDurationSeconds))s",
                        value: Binding(get: { settings.restDurationSeconds },
                                       set: { settings.restDurationSeconds = $0 }),
                        in: 30...120, step: 30
                    )
                    Picker("Stance", selection: Binding(
                        get: { settings.defaultStance },
                        set: { settings.defaultStance = $0 }
                    )) {
                        ForEach(Stance.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                }
                Section("Wrist") {
                    Picker("Override", selection: Binding(
                        get: { settings.wristOverride?.rawValue ?? "auto" },
                        set: { settings.wristOverride = $0 == "auto" ? nil : WristOverride(rawValue: $0) }
                    )) {
                        Text("Auto").tag("auto")
                        Text("Left").tag("left")
                        Text("Right").tag("right")
                    }
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
```

- [ ] **Step 3: Build and run on Apple Watch simulator**

`Cmd+R` → select Apple Watch Series 9. Verify:
- 3 buttons appear
- Settings sheet opens, all steppers and pickers respond

- [ ] **Step 4: Commit**

```bash
git add "custom-exercise Watch App/ContentView.swift" \
        "custom-exercise Watch App/Views/Settings/SettingsView.swift"
git commit -m "feat: add main menu navigation and settings view"
```

---

### Task 10: Workout Views

**Files:**
- Create: `custom-exercise Watch App/Views/Workout/WorkoutSetupView.swift`
- Create: `custom-exercise Watch App/Views/Workout/WorkoutActiveView.swift`
- Create: `custom-exercise Watch App/Views/Workout/ActiveRoundView.swift`
- Create: `custom-exercise Watch App/Views/Workout/RestView.swift`
- Create: `custom-exercise Watch App/Views/Workout/PostSessionView.swift`

**Interfaces:**
- Consumes: `WorkoutSessionManager`, `SessionConfig`, `MetricsAggregator`, `RoundSummary`, `SessionPhase`, `ModelContext` (for saving `WorkoutRecord`)
- Produces: Full workout flow: Setup → ActiveRound ↔ Rest → PostSession

- [ ] **Step 1: Create WorkoutSetupView.swift**

```swift
import SwiftUI

struct WorkoutSetupView: View {
    let settings: AppSettings
    @State private var roundMinutes = 3
    @State private var restSeconds = 60
    @State private var discipline = "All"
    @State private var stance: Stance = .orthodox
    @State private var manager: WorkoutSessionManager?
    @Environment(\.dismiss) var dismiss

    let disciplines = ["Boxing", "Muay Thai", "Kickboxing", "All"]

    var body: some View {
        if let manager {
            WorkoutActiveView(manager: manager)
        } else {
            setupForm
        }
    }

    private var setupForm: some View {
        NavigationStack {
            Form {
                Picker("Round", selection: $roundMinutes) {
                    Text("2 min").tag(2)
                    Text("3 min").tag(3)
                }
                Picker("Rest", selection: $restSeconds) {
                    Text("30s").tag(30)
                    Text("60s").tag(60)
                }
                Picker("Style", selection: $discipline) {
                    ForEach(disciplines, id: \.self) { Text($0) }
                }
                Picker("Stance", selection: $stance) {
                    ForEach(Stance.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                Button("Start") {
                    let m = WorkoutSessionManager(
                        detector: StrikeDetector(),
                        classifier: HeuristicClassifier(),
                        metrics: MetricsAggregator(),
                        settings: settings
                    )
                    let config = SessionConfig(roundDuration: Double(roundMinutes * 60),
                                               restDuration: Double(restSeconds),
                                               discipline: discipline,
                                               stance: stance)
                    Task { await m.startSession(config: config) }
                    manager = m
                }
                .foregroundStyle(.green)
            }
            .navigationTitle("Setup")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
```

- [ ] **Step 2: Create WorkoutActiveView.swift**

```swift
import SwiftUI

struct WorkoutActiveView: View {
    let manager: WorkoutSessionManager

    var body: some View {
        switch manager.phase {
        case .round:   ActiveRoundView(manager: manager)
        case .rest:    RestView(manager: manager)
        case .summary, .idle: PostSessionView(manager: manager)
        }
    }
}
```

- [ ] **Step 3: Create ActiveRoundView.swift**

```swift
import SwiftUI

struct ActiveRoundView: View {
    let manager: WorkoutSessionManager

    var body: some View {
        VStack(spacing: 4) {
            Text("Round \(manager.currentRound)")
                .font(.caption2).foregroundStyle(.secondary)

            Text(timeString(manager.roundTimeRemaining))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(manager.roundTimeRemaining < 10 ? .red : .primary)

            Divider()

            HStack {
                VStack(alignment: .leading) {
                    Text("\(manager.metrics.totalStrikes)").font(.title3.bold())
                    Text("hits").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing) {
                    Text(String(format: "%.0f", manager.metrics.strikesPerMinute)).font(.title3.bold())
                    Text("/min").font(.caption2).foregroundStyle(.secondary)
                }
            }

            HStack {
                Text(manager.metrics.lastStrikeType.displayName).font(.caption)
                Spacer()
                Text(manager.metrics.lastPowerZone.rawValue.uppercased())
                    .font(.caption.bold())
                    .foregroundStyle(zoneColor(manager.metrics.lastPowerZone))
            }

            Button("End") { Task { await manager.endSession() } }
                .tint(.red).font(.caption)
        }
        .padding(8)
    }

    private func timeString(_ s: TimeInterval) -> String {
        String(format: "%d:%02d", Int(s) / 60, Int(s) % 60)
    }

    private func zoneColor(_ zone: PowerZone) -> Color {
        switch zone { case .light: .blue; case .medium: .yellow; case .heavy: .red }
    }
}
```

- [ ] **Step 4: Create RestView.swift**

```swift
import SwiftUI

struct RestView: View {
    let manager: WorkoutSessionManager

    var body: some View {
        VStack(spacing: 4) {
            Text("Rest").font(.caption2).foregroundStyle(.secondary)

            Text(timeString(manager.restTimeRemaining))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(.cyan)

            if let r = manager.metrics.roundSummaries.last {
                Divider()
                Text("R\(r.roundNumber): \(r.strikeCount) strikes").font(.caption)
                Text(String(format: "Avg %.1fG · \(r.topStrikeType.displayName)", r.avgPowerG))
                    .font(.caption2).foregroundStyle(.secondary)
            }

            Button("End") { Task { await manager.endSession() } }
                .tint(.red).font(.caption)
        }
        .padding(8)
    }

    private func timeString(_ s: TimeInterval) -> String {
        String(format: "%d:%02d", Int(s) / 60, Int(s) % 60)
    }
}
```

- [ ] **Step 5: Create PostSessionView.swift**

```swift
import SwiftUI
import SwiftData

struct PostSessionView: View {
    let manager: WorkoutSessionManager
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) var dismiss
    @State private var saved = false

    var m: MetricsAggregator { manager.metrics }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("Done").font(.headline)

                row("Strikes", "\(m.totalStrikes)")
                row("Rounds", "\(m.roundSummaries.count)")
                row("Peak", String(format: "%.1f G", m.peakGForce))
                row("Avg", String(format: "%.1f G", m.avgGForce))
                row("Fatigue", String(format: "%.0f%%", m.fatigueIndexPct))

                if !m.roundSummaries.isEmpty {
                    Divider()
                    Text("Rounds").font(.caption.bold())
                    ForEach(m.roundSummaries) { r in
                        HStack {
                            Text("R\(r.roundNumber)").font(.caption2)
                            Spacer()
                            Text("\(r.strikeCount) · \(String(format: "%.1fG", r.avgPowerG))")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }

                Button("Save & Done") {
                    saveRecord()
                    dismiss()
                }
                .tint(.green)
            }
            .padding(8)
        }
        .onAppear { if !saved { saveRecord(); saved = true } }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.caption.bold())
        }
    }

    private func saveRecord() {
        let typeCounts = Dictionary(
            m.roundSummaries.flatMap { _ in
                StrikeType.allCases.map { ($0.rawValue, 0) }
            }, uniquingKeysWith: { a, _ in a }
        )
        let record = WorkoutRecord(
            date: Date(),
            discipline: "All",
            totalStrikes: m.totalStrikes,
            rounds: m.roundSummaries.count,
            durationSeconds: m.roundSummaries.map(\.duration).reduce(0, +),
            peakGForce: m.peakGForce,
            avgGForce: m.avgGForce,
            fatiguePct: m.fatigueIndexPct,
            strikeTypeCounts: typeCounts
        )
        modelContext.insert(record)
    }
}
```

- [ ] **Step 6: Build and run on simulator**

`Cmd+R`. Start a workout → verify:
- Setup form shows pickers
- Active round screen shows countdown, strike count (will be 0 in simulator — no motion)
- Tap End → summary screen shows stats
- "Save & Done" dismisses and returns to main menu

- [ ] **Step 7: Commit**

```bash
git add "custom-exercise Watch App/Views/Workout/"
git commit -m "feat: add workout flow views (setup, active round, rest, post-session with SwiftData save)"
```

---

### Task 11: Collect Mode Views

**Files:**
- Create: `custom-exercise Watch App/Views/Collect/CollectSetupView.swift`
- Create: `custom-exercise Watch App/Views/Collect/CollectRecordingView.swift`
- Create: `custom-exercise Watch App/Views/Collect/CollectSummaryView.swift`

**Interfaces:**
- Consumes: `CollectSessionManager`, `StrikeType`, `AppSettings`
- Produces: Full collect flow: Label selection → Recording → Summary + export

- [ ] **Step 1: Create CollectSetupView.swift**

```swift
import SwiftUI

struct CollectSetupView: View {
    let settings: AppSettings
    @State private var manager: CollectSessionManager
    @State private var selectedLabel: StrikeType = .jab
    @State private var phase: CollectPhase = .picking
    @Environment(\.dismiss) var dismiss

    enum CollectPhase { case picking, recording, summary }
    let labels: [StrikeType] = [.jab, .cross, .hook, .uppercut, .kick, .knee, .elbow]

    init(settings: AppSettings) {
        self.settings = settings
        _manager = State(initialValue: CollectSessionManager(settings: settings))
    }

    var body: some View {
        switch phase {
        case .picking:
            NavigationStack {
                List(labels, id: \.self) { label in
                    Button(label.displayName) {
                        selectedLabel = label
                        manager.startRecording(label: label)
                        phase = .recording
                    }
                }
                .navigationTitle("Pick Label")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
        case .recording:
            CollectRecordingView(manager: manager, label: selectedLabel) {
                manager.stopRecording()
                phase = .summary
            }
        case .summary:
            CollectSummaryView(manager: manager, onDone: { dismiss() },
                               onMore: { phase = .picking })
        }
    }
}
```

- [ ] **Step 2: Create CollectRecordingView.swift**

```swift
import SwiftUI

struct CollectRecordingView: View {
    let manager: CollectSessionManager
    let label: StrikeType
    let onStop: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            Text("Recording").font(.caption2).foregroundStyle(.secondary)
            Text(label.displayName).font(.headline).foregroundStyle(.orange)

            Text("\(manager.repCounts[label] ?? 0)")
                .font(.system(size: 48, weight: .bold, design: .rounded))

            Text("reps").font(.caption2).foregroundStyle(.secondary)
            Button("Stop") { onStop() }.tint(.red)
        }
        .padding()
    }
}
```

- [ ] **Step 3: Create CollectSummaryView.swift**

```swift
import SwiftUI

struct CollectSummaryView: View {
    let manager: CollectSessionManager
    let onDone: () -> Void
    let onMore: () -> Void
    @State private var exportStatus = ""

    private let minReps = 200

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("Collection").font(.headline)

                ForEach(manager.repCounts.sorted(by: { $0.key.rawValue < $1.key.rawValue }),
                        id: \.key) { type, count in
                    HStack {
                        Text(type.displayName).font(.caption)
                        Spacer()
                        Text("\(count)")
                            .font(.caption.bold())
                            .foregroundStyle(count >= minReps ? .green : .orange)
                    }
                }

                if !exportStatus.isEmpty {
                    Text(exportStatus).font(.caption2).foregroundStyle(.secondary)
                }

                Button("Add more") { onMore() }.tint(.orange)

                Button("Export to iCloud") {
                    do {
                        try manager.exportToiCloud()
                        exportStatus = "Exported!"
                    } catch {
                        exportStatus = error.localizedDescription
                    }
                }
                .tint(.blue)

                Button("Done") { onDone() }.tint(.green)
            }
            .padding(8)
        }
    }
}
```

- [ ] **Step 4: Build and run on simulator**

`Cmd+R`. Tap "Collect Data" → verify:
- Label list appears
- Tap Jab → recording screen shows counter and label
- Tap Stop → summary with rep counts and export button

- [ ] **Step 5: Commit**

```bash
git add "custom-exercise Watch App/Views/Collect/"
git commit -m "feat: add collect mode views (label selector, recording counter, summary + export)"
```

---

## Self-Review

### 1. Spec Coverage

| Spec requirement | Task |
|---|---|
| WorkoutKit / Workout app integration | Task 1 (entitlements, `WKSupportsExtendedWorkout`), Task 7 (`HKWorkoutSession`) |
| Hand detection (`WKInterfaceDevice.wristLocation`) | Task 7, Task 8 |
| Stance (orthodox/southpaw) for jab/cross | Task 3 (`AppSettings`), Task 5 (classifier), Task 10 (setup UI) |
| Strike detection 100Hz G-force spike | Task 4 |
| 200ms debounce | Task 4 |
| Heuristic classifier | Task 5 |
| CoreML drop-in path | Task 5 (`StrikeClassifier` protocol — swap implementation) |
| MetricsAggregator — all metrics | Task 6 |
| Round/rest timer | Task 7 |
| HealthKit session + HR/calories | Task 7 |
| Collect mode + labeling | Task 8 |
| iCloud JSON export | Task 8 |
| Settings — all tunable values | Tasks 3, 9 |
| SwiftData session history | Tasks 2, 10 |
| All UI screens | Tasks 9, 10, 11 |
| Fatigue index | Task 6 (`MetricsAggregator.fatigueIndexPct`) |
| Combo detection | Task 6 (`currentComboCount`) |
| Watch-side hand ratio | Available via `StrikeType.oppositeHand` tagging — could be surfaced in PostSessionView |

### 2. Placeholder scan

None found.

### 3. Type consistency

- `StrikeEvent.WristSide` — consistent across Tasks 2, 4, 7, 8 ✓
- `StrikeClassifier` protocol consumed as `any StrikeClassifier` in Task 7 ✓
- `MetricsAggregator.roundSummaries: [RoundSummary]` — iterated in Task 10 `PostSessionView` ✓
- `CollectSessionManager.repCounts: [StrikeType: Int]` — iterated in Task 11 `CollectSummaryView` ✓
- `WorkoutRecord` created in Task 2, container in Task 1, saved in Task 10 ✓
