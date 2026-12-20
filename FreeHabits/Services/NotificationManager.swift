//
//  NotificationManager.swift
//  FreeHabits
//
//  Created by Jonas Gunklach on 17.04.26.
//

import UserNotifications
import Foundation
import SwiftData

@MainActor
final class NotificationManager {
    static let shared = NotificationManager()
    private let eveningNudgeID = "evening_nudge"
    private let reminderPrefix = "habit_reminder_"
    private let pendingCountKey = "pendingHabitCount"
    private var scheduleRevision = 0

    private init() {}

    // MARK: Permission

    func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    var isAuthorized: Bool {
        get async {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            return settings.authorizationStatus == .authorized
        }
    }

    // MARK: Schedule

    /// Schedules (or reschedules) a daily reminder for a habit at the given time-of-day offset.
    func scheduleReminder(for habit: Habit) {
        guard let reminderTime = habit.reminderTime else {
            removeReminder(for: habit)
            return
        }

        let center = UNUserNotificationCenter.current()
        let identifier = notificationID(for: habit)
        scheduleRevision += 1

        let content = UNMutableNotificationContent()
        content.title = habit.name
        content.body = reminderBody(locale: AppLanguage.current.locale)
        content.sound = .default

        let totalSeconds = Int(reminderTime)
        var components = DateComponents()
        components.hour = totalSeconds / 3600
        components.minute = (totalSeconds % 3600) / 60

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: identifier,
                                            content: content,
                                            trigger: trigger)

        center.add(request) { _ in }
    }

    func removeReminder(for habit: Habit) {
        scheduleRevision += 1
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [notificationID(for: habit)])
    }

    // MARK: Evening nudge

    /// Schedules a one-off evening notification if not all habits are done.
    /// Should be called after the user dismisses a completion to re-evaluate.
    func scheduleEveningNudge(pendingCount: Int) {
        let center = UNUserNotificationCenter.current()
        scheduleRevision += 1

        guard pendingCount > 0 else {
            center.removePendingNotificationRequests(withIdentifiers: [eveningNudgeID])
            return
        }

        let content = UNMutableNotificationContent()
        localizeEveningNudge(content, pendingCount: pendingCount, locale: AppLanguage.current.locale)
        content.sound = .default

        var components = DateComponents()
        components.hour = 20
        components.minute = 0

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: eveningNudgeID, content: content, trigger: trigger)
        center.add(request) { _ in }
    }

    /// Update existing requests in place, including requests scheduled by older versions.
    func refreshPendingLanguage(locale: Locale) async {
        let center = UNUserNotificationCenter.current()
        while !Task.isCancelled {
            let revision = scheduleRevision
            let requests = await center.pendingNotificationRequests()
            guard !Task.isCancelled else { return }
            // Retry if a habit was edited or marked complete while the snapshot was loading.
            guard revision == scheduleRevision else { continue }

            for request in requests {
                guard let content = request.content.mutableCopy() as? UNMutableNotificationContent else {
                    continue
                }
                if request.identifier.hasPrefix(reminderPrefix) {
                    content.body = reminderBody(locale: locale)
                } else if request.identifier == eveningNudgeID,
                          let count = countForEveningNudge(request.content) {
                    localizeEveningNudge(content, pendingCount: count, locale: locale)
                } else {
                    continue
                }

                let newCount = content.userInfo[pendingCountKey] as? Int
                let oldCount = request.content.userInfo[pendingCountKey] as? Int
                guard content.title != request.content.title || content.body != request.content.body || newCount != oldCount
                else { continue }
                let updated = UNNotificationRequest(
                    identifier: request.identifier,
                    content: content,
                    trigger: request.trigger
                )
                center.add(updated) { _ in }
            }
            return
        }
    }

    // MARK: Private

    private func reminderBody(locale: Locale) -> String {
        AppLanguage.text("Time to build your habit 💪", locale: locale)
    }

    private func localizeEveningNudge(
        _ content: UNMutableNotificationContent,
        pendingCount: Int,
        locale: Locale
    ) {
        content.title = AppLanguage.text("Don't break the streak!", locale: locale)
        content.body = AppLanguage.text("\(pendingCount) habit left for today.", locale: locale)
        var userInfo = content.userInfo
        userInfo[pendingCountKey] = pendingCount
        content.userInfo = userInfo
    }

    private func countForEveningNudge(_ content: UNNotificationContent) -> Int? {
        if let count = content.userInfo[pendingCountKey] as? Int { return count }
        // Before localization, the English body was the only place that stored the count.
        let parts = content.body.split(separator: " ", maxSplits: 1)
        guard parts.count == 2,
              parts[1] == "habit left for today." || parts[1] == "habits left for today."
        else { return nil }
        return Int(parts[0])
    }

    private func notificationID(for habit: Habit) -> String {
        "\(reminderPrefix)\(habit.persistentModelID)"
    }
}
