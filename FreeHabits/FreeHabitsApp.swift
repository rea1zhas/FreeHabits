//
//  FreeHabitsApp.swift
//  FreeHabits
//
//  Created by Jonas Gunklach on 17.04.26.
//

import SwiftUI
import SwiftData

@main
struct FreeHabitsApp: App {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .system

    var sharedModelContainer: ModelContainer = {
        let config = ModelConfiguration(cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: Habit.self, HabitCompletion.self, configurations: config)
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            let locale = language.locale
            Group {
                if hasCompletedOnboarding {
                    ContentView()
                } else {
                    OnboardingView(hasCompletedOnboarding: $hasCompletedOnboarding)
                }
            }
            .environment(\.locale, locale)
            .task(id: locale.identifier) {
                await NotificationManager.shared.refreshPendingLanguage(locale: locale)
            }
        }
        .modelContainer(sharedModelContainer)
    }
}
