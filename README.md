# Custom Exercise — Striking Martial Arts Tracker

Apple Watch app for analyzing striking martial arts (boxing, Muay Thai, kickboxing) integrated with the built-in Workout app.

## Features

- **Workout Mode** — live session with real-time strike detection, power scoring, and round timer
- **Collect Mode** — record labeled strike data, export to iCloud for CoreML training
- **Workout App Integration** — launches automatically when started from the built-in Workout app
- **Wrist/hand detection** — reads `WKInterfaceDevice.wristLocation`; configurable stance (orthodox/southpaw) for jab/cross labeling

### Metrics

| Metric | Description |
|--------|-------------|
| Strike count | Total and per-type (jab, cross, hook, uppercut, kick, knee, elbow) |
| Peak G-force | Max acceleration magnitude per strike |
| Power zone | Light (<3G), Medium (3–6G), Heavy (>6G) |
| Pace | Strikes per minute over last 60s |
| Combo detection | ≥3 strikes within 2s |
| Fatigue index | First-round avg G vs last-round avg G |

### Strike Detection

- `CMDeviceMotion.userAcceleration` at 100 Hz (gravity pre-removed)
- Threshold: **2.5G**, debounce: **200ms**
- 100-sample ring buffer per event

### Strike Classification (Phase 1 — Heuristic)

| Strike | Rule |
|--------|------|
| Kick | window ≥ 20 samples AND peakG < 3.5G |
| Uppercut | Y-axis dominant |
| Hook | X-axis dominant |
| Jab / Cross | Z-axis dominant → resolved by stance + wrist |

Phase 2: drop in a CoreML model trained from Collect Mode data. Swap via `StrikeClassifier` protocol — no other changes needed.

## Architecture

```
Engine/
  MotionProvider.swift          CMMotionManager protocol wrapper
  StrikeDetector.swift          100Hz sampling, ring buffer, debounce
  StrikeClassifierProtocol.swift  StrikeClassifier drop-in protocol
  HeuristicClassifier.swift     Rule-based classifier (Phase 1)
  MetricsAggregator.swift       Pace, combo, fatigue aggregation

Session/
  WorkoutSessionManager.swift   HKWorkoutSession + round/rest timer
  CollectSessionManager.swift   Labeled data collection + iCloud export

Models/
  StrikeEvent.swift             Single detected strike
  StrikeType.swift              jab/cross/hook/uppercut/kick/knee/elbow
  PowerZone.swift               light/medium/heavy thresholds
  AppSettings.swift             Persisted user preferences (UserDefaults)
  WorkoutRecord.swift           SwiftData session history
  SensorSample.swift            Raw IMU sample (ax/ay/az/gx/gy/gz)

App/
  AppDelegate.swift             WKApplicationDelegate — handles Workout app launch
  WorkoutLaunchState.swift      @Observable singleton — passes HKWorkoutConfiguration

Views/
  Workout/                      Setup → Active round → Rest → Post-session
  Collect/                      Setup → Recording → Summary + export
  Settings/                     Stance, wrist override, threshold
```

## Requirements

- watchOS 26 (Xcode 26)
- Physical Apple Watch (CMMotionManager not available in simulator)
- iCloud account for Collect Mode export

## Entitlements

```xml
com.apple.developer.healthkit
com.apple.developer.workout-processing
com.apple.developer.ubiquity-kvstore-identifier
```

## Collect Mode → CoreML Pipeline

1. Wear watch, open app → **Collect Data**
2. Select strike type, record 20–50 reps per class
3. Export → saves `strikes_YYYY-MM-DD_HHmm.json` to iCloud Drive
4. On Mac: open iCloud Drive, run Create ML (or custom script) on exported JSON
5. Drop compiled `.mlmodel` into Xcode → implement `StrikeClassifier` → app auto-loads on next build

Exported JSON schema:

```json
[
  {
    "label": "jab",
    "timestamp": 1234567890.0,
    "peakG": 3.2,
    "window": [
      { "ax": 0.1, "ay": -0.3, "az": 2.9, "gx": 0.0, "gy": 0.1, "gz": -0.2, "timestamp": 1234567889.99 }
    ]
  }
]
```

## Build & Run

Open `custom-exercise.xcodeproj` in Xcode 26, select the Watch App scheme, deploy to a paired Apple Watch.

Tests run on simulator (except motion hardware tests):

```bash
xcodebuild test \
  -project custom-exercise.xcodeproj \
  -scheme "custom-exercise Watch App" \
  -destination "platform=watchOS Simulator,name=Apple Watch Series 11 (46mm)"
```

## Blocker
- Apple watch still can't connect to XCode
- Need paid Apple developer subscription to use iCloud capability 
