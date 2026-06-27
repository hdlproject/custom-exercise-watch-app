//
//  ContentView.swift
//  custom-exercise Watch App
//
//  Created by Hendra Danu Laksana on 27/06/26.
//

import SwiftUI
import HealthKit

struct ContentView: View {
    @State private var settings = AppSettings()
    @State private var showWorkout = false
    @State private var showCollect = false
    @State private var showSettings = false
    private var launchState = WorkoutLaunchState.shared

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
            WorkoutSetupView(settings: settings,
                             prefilledConfig: consumePendingConfig())
        }
        .fullScreenCover(isPresented: $showCollect) {
            CollectSetupView(settings: settings)
        }
        .fullScreenCover(isPresented: $showSettings) {
            SettingsView(settings: settings)
        }
        .onChange(of: launchState.pendingConfiguration) { _, config in
            if config != nil { showWorkout = true }
        }
    }

    private func consumePendingConfig() -> HKWorkoutConfiguration? {
        let config = launchState.pendingConfiguration
        launchState.pendingConfiguration = nil
        return config
    }
}

#Preview {
    ContentView()
}
 