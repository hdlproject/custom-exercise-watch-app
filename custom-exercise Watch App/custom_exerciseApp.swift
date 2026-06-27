//
//  custom_exerciseApp.swift
//  custom-exercise Watch App
//
//  Created by Hendra Danu Laksana on 27/06/26.
//

import SwiftUI
import SwiftData

@main
struct custom_exercise_Watch_AppApp: App {
    @WKApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: WorkoutRecord.self)
    }
}
