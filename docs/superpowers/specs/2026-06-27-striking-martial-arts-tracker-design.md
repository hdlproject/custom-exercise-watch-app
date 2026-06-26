# Striking Martial Arts Tracker — Design Spec
Date: 2026-06-27

## Overview

Apple Watch app for analyzing striking martial arts (boxing, Muay Thai, kickboxing). Integrated with the built-in Workout app via WorkoutKit. Tracks power, volume, strike type, HR, and session structure. Built for personal use.

**Minimum OS:** watchOS 10  
**Device:** Apple Watch (single wrist)  
**Target disciplines:** Boxing / Muay Thai / Kickboxing / Full striking spectrum

---

## Architecture

### 3-Layer Stack

```
WorkoutKit (Workout app integration)
    ↓
Session Layer — HKWorkoutSession + HKLiveWorkoutBuilder
    ↓
Motion Engine — CMMotionManager @ 100Hz
    ├── StrikeDetector (rule-based G-force threshold)
    ├── StrikeClassifier (heuristic Phase 1 → CoreML Phase 2)
    └── MetricsAggregator (power / count / pace / HR)
```

### Two App Modes

- **WorkoutMode** — live session with full metrics, WorkoutKit integration. Works day 1 with heuristic classification. CoreML model is an optional drop-in upgrade.
- **CollectMode** — auto-labels detected strikes using rule-based detector, exports labeled dataset to iCloud for training.

### Hand Detection

`WKInterfaceDevice.current().wristLocation` on launch determines watch-side hand (left/right). Stored in session context. Manual override available in Settings.

---

## Strike Detection Algorithm

```
CMMotionManager (100Hz)
    → RingBuffer (1s sliding window)
    → magnitude = √(ax² + ay² + az²) - gravity_baseline
    → spike > 2.5G threshold + minimum 200ms gap between strikes
    → StrikeEvent (timestamp, peak_g, axis_vector, 1s sensor window)
```

**Window capture:** 500ms pre-spike + 500ms post-spike saved per StrikeEvent for classification and training data.

**False positive mitigation:** Minimum inter-strike interval (200ms). Gravity baseline via running average. Tunable threshold in Settings.

---

## Strike Classification

### Phase 1 — Heuristic (day 1)

Dominant axis of acceleration vector during strike window:

| Dominant axis | Classification |
|---|---|
| Z-axis (forward) | Jab / Cross |
| X-axis (lateral) | Hook |
| Y-axis (up) + Z | Uppercut |
| Long duration + lower peak G | Kick |
| Very short, close-range Z | Elbow (Phase 2 reliable; Phase 1 low confidence) |
| Y-axis + low G, proximate | Knee (Phase 2 reliable; Phase 1 low confidence) |

Jab vs Cross disambiguation: watch detects only the watch-arm's strikes directly. Watch on left wrist + orthodox stance = watch arm throws jab. App uses wrist location + user-selected stance (orthodox/southpaw, set in Setup Screen) to label watch-arm strikes correctly. Non-watch-arm strikes are not detectable from motion data alone — counted in total but labeled "opposite hand" generically.

### Phase 2 — CoreML (drop-in upgrade)

- Replace heuristic classifier with `MLModel.prediction(from: sensorWindow)`
- Same `StrikeClassifier` interface — single class swap, no other changes
- Model loaded from iCloud Documents on launch; falls back to heuristic if absent
- Model trained externally via Create ML on Mac using exported CollectMode dataset

---

## Metrics

### Core — Power (always available)
- Peak G-force per strike
- Average force per strike
- Power zone per strike: Light (<3G) / Medium (3–6G) / Heavy (>6G) — thresholds tunable
- Power trend over session (per-round average, fatigue curve)
- Session peak power record

### Volume
- Total strikes
- Strikes per round
- Strikes per minute (pace)
- Work/rest ratio

### Classification
- Strike type breakdown (Jab / Cross / Hook / Uppercut / Kick / Knee / Elbow)
- Combination detection: 3+ strikes within 2s window
- Watch-side hand ratio (% strikes from watch arm)

### Physiological
- HR zones (Zone 1–5) correlated with strike intensity
- Active calories (via HealthKit)
- Fatigue index: power drop % from session peak to last round

### Session Structure
- Configurable round timer (2min / 3min / custom)
- Rest timer (30s / 60s / custom)
- Round count

---

## Data Flow

### Workout Mode
```
CMMotionManager → StrikeDetector → StrikeEvent
StrikeEvent → StrikeClassifier → typed StrikeEvent
typed StrikeEvent → MetricsAggregator (@Observable) → SwiftUI
HKLiveWorkoutBuilder → streams HR + calories
Session end → HKWorkoutSession.end() → saves to Health app
```

### Collect Mode
```
CMMotionManager → StrikeDetector → StrikeEvent
StrikeEvent + currentLabel → DataCollector → in-memory dataset
Export → serialize to CSV → FileManager → iCloud Documents
```

### Phase 2 Model Loading
```
App launch → check iCloud Documents for .mlmodel file
Found → load MLModel → StrikeClassifier uses CoreML
Not found → StrikeClassifier uses heuristic
```

---

## UI Screens

### Main Menu
- Start Workout
- Collect Data
- Settings

### Workout Flow

**Setup Screen**
- Round duration: 2min / 3min / custom
- Rest duration: 30s / 60s / custom
- Discipline: Boxing / Muay Thai / Kickboxing / All
- Stance: Orthodox / Southpaw (affects jab/cross labeling)
- Hand: auto-detected label, tap to flip

**Active Round Screen**
- Round timer (prominent, top)
- Strike count + current pace (strikes/min)
- Last strike: type label + power zone color
- HR zone indicator

**Rest Screen**
- Rest countdown
- Round summary: strikes, avg power, top strike type

**Post-Session Summary**
- Total strikes, rounds, duration
- Power chart per round (fatigue curve)
- Strike type breakdown
- HR zone distribution
- Fatigue index

### Collect Mode Flow

**Label Selector**
- Jab / Cross / Hook / Uppercut / Kick / Knee / Elbow

**Recording Screen**
- Rep counter per label
- Live strike flash on detection
- Stop button

**Collection Summary**
- Reps per label
- Export readiness indicator (min 200 reps per class recommended)
- Export to iCloud button

### Settings
- Wrist detection: auto / left / right override
- Power zone thresholds (Light/Medium/Heavy G-force values)
- Default round duration
- Default rest duration
- Model status: Heuristic / CoreML (shows model file date if loaded)

---

## Technical Stack

| Concern | Technology |
|---|---|
| UI | SwiftUI (watchOS) |
| Workout integration | WorkoutKit, HKWorkoutSession, HKLiveWorkoutBuilder |
| Motion sensing | CMMotionManager (CoreMotion) @ 100Hz |
| ML inference | CoreML (MLModel) |
| ML training | Create ML on Mac (external, user-driven) |
| Health data | HealthKit |
| Session history | SwiftData |
| Settings | UserDefaults |
| Dataset export | FileManager + iCloud Documents |
| State management | @Observable (Swift 5.9+) |
| Hand detection | WKInterfaceDevice.wristLocation |

## Required Entitlements
- HealthKit (read/write)
- WorkoutKit
- iCloud Documents (com.apple.developer.icloud-container-identifiers)

---

## Phase Summary

| Phase | What works |
|---|---|
| Phase 1 (day 1) | Full workout tracking, power/volume/HR metrics, heuristic strike classification, CollectMode data capture |
| Phase 2 (after training) | Accurate strike type classification via personal CoreML model, improved combo detection |

Phase 2 trigger: user exports CollectMode dataset → trains model in Create ML on Mac → uploads `.mlmodel` to iCloud → app auto-loads on next launch.

---

## Out of Scope
- iPhone companion app
- On-device model training
- Social/sharing features
- Audio coaching
- Payment / App Store release
