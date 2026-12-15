import Foundation
import os
import UserNotifications
import CaptiveCore

/// "Speak it again" reminders and the trial-ending reminder, as local
/// notifications. The timing is decided by `ReminderPlanner` (pure, tested in
/// CaptiveCore); this type only turns the plan into notification requests.
///
/// A reminder carries Answer it (a short excerpt of the verse, with the
/// reference in the language the answer was written in, "Isaías 26:3", as the
/// title) and Beat it (the declaration). Lock screen privacy: it never shows
/// the user's own thought text, and it leaves the rebuke out because the
/// rebuke names the struggle ("Lust, ...") and could show on a lock screen.
/// The Speak it screen the notification opens shows all three parts.
final class LocalReminderService: ReminderScheduling {
    static let speakCategoryIdentifier = "SPEAK_IT_AGAIN"
    static let speakNowActionIdentifier = "SPEAK_IT_NOW"
    static let thoughtIDKey = "thoughtID"
    static let trialEndingIdentifier = "trial-ending"
    /// Longest verse excerpt in a reminder body.
    static let verseCharacterLimit = 140

    private let calendar: Calendar
    private let serial = SerialRunner()
    private static let logger = Logger(subsystem: "com.franchiz.takeitcaptive", category: "reminders")

    init(calendar: Calendar = .autoupdatingCurrent) {
        self.calendar = calendar
        LocalReminderService.registerCategories()
    }

    /// Registers the "Speak it again" category with its "Speak it now" action,
    /// and Storm mode's "storms return" category with its "Speak to it"
    /// action. `setNotificationCategories` replaces every category the app
    /// has, so any future category must be added here, not registered
    /// elsewhere.
    static func registerCategories() {
        let speakNow = UNNotificationAction(identifier: speakNowActionIdentifier,
                                            title: String(localized: "Speak it now"),
                                            options: [.foreground])
        let category = UNNotificationCategory(identifier: speakCategoryIdentifier,
                                              actions: [speakNow],
                                              intentIdentifiers: [],
                                              options: [])
        let speakToStorm = UNNotificationAction(identifier: StormNotificationService.speakActionIdentifier,
                                                title: String(localized: "Speak to it",
                                                              comment: "Action on a storm notification: opens a storm round."),
                                                options: [.foreground])
        let stormCategory = UNNotificationCategory(identifier: StormNotificationService.categoryIdentifier,
                                                   actions: [speakToStorm],
                                                   intentIdentifiers: [],
                                                   options: [])
        // Morning and evening check-ins: tapping one opens its screen.
        let checkInCategory = UNNotificationCategory(identifier: CheckInNotificationService.categoryIdentifier,
                                                     actions: [],
                                                     intentIdentifiers: [],
                                                     options: [])
        UNUserNotificationCenter.current().setNotificationCategories([category, stormCategory, checkInCategory])
    }

    // MARK: - ReminderScheduling

    func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            LocalReminderService.logger.error("Notification authorization request failed")
            return false
        }
    }

    func reschedule(thoughts: [ThoughtRecord], settings: UserSettings, isSubscribed: Bool) async {
        let calendar = self.calendar
        // Serialized: two overlapping reschedules (a capture and a settings
        // change) could otherwise interleave remove and add, and leave stale
        // reminders from the older plan behind.
        await serial.run {
            let center = UNUserNotificationCenter.current()
            await LocalReminderService.removePendingSpeakReminders(center: center)

            guard settings.remindersEnabled else { return }
            guard await LocalReminderService.canDeliver(center: center) else { return }

            let plan = ReminderPlanner.plan(thoughts: thoughts,
                                            settings: settings,
                                            isSubscribed: isSubscribed,
                                            now: Date(),
                                            calendar: calendar)
            var byID: [UUID: ThoughtRecord] = [:]
            for thought in thoughts where byID[thought.id] == nil {
                byID[thought.id] = thought
            }

            var scheduled = 0
            for reminder in plan {
                guard let thought = byID[reminder.thoughtID] else { continue }
                let request = LocalReminderService.request(for: reminder, thought: thought, calendar: calendar)
                do {
                    try await center.add(request)
                    scheduled += 1
                } catch {
                    LocalReminderService.logger.error("Adding a reminder failed")
                }
            }
            // Counts only. Never thought text.
            let scheduledCount = scheduled
            LocalReminderService.logger.info("Scheduled \(scheduledCount, privacy: .public) speak-it-again reminders")
        }
    }

    func scheduleTrialEndingReminder(trialEndsAt: Date) async {
        let calendar = self.calendar
        await serial.run {
            let center = UNUserNotificationCenter.current()
            center.removePendingNotificationRequests(withIdentifiers: [LocalReminderService.trialEndingIdentifier])

            let fireDate = trialEndsAt.addingTimeInterval(-24 * 60 * 60)
            guard fireDate > Date() else { return }

            let content = UNMutableNotificationContent()
            content.title = String(localized: "Take It Captive")
            content.body = String(localized: "Your free trial ends tomorrow. Keep answering every thought, or cancel anytime in Settings.")
            content.sound = .default

            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: LocalReminderService.trialEndingIdentifier,
                                                content: content,
                                                trigger: trigger)
            do {
                try await center.add(request)
            } catch {
                LocalReminderService.logger.error("Adding the trial reminder failed")
            }
            // TODO(paywall): this does not ask for permission. If the user
            // never granted notifications, the "We'll remind you" promise
            // cannot be kept; the paywall/onboarding owner should call
            // `requestAuthorization()` before starting the trial if needed.
        }
    }

    func cancelAll() async {
        await serial.run {
            let center = UNUserNotificationCenter.current()
            center.removeAllPendingNotificationRequests()
            center.removeAllDeliveredNotifications()
        }
    }

    // MARK: - Building requests

    static func request(for reminder: PlannedReminder, thought: ThoughtRecord,
                        calendar: Calendar) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = thought.verseReference
        // The rebuke stays off the lock screen (see the type's note).
        content.body = body(rebuke: "", verse: thought.verseText, declaration: thought.declaration)
        content.sound = .default
        content.categoryIdentifier = speakCategoryIdentifier
        content.threadIdentifier = "speak-\(thought.id.uuidString)"
        content.userInfo = [thoughtIDKey: thought.id.uuidString]

        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger)
    }

    /// Name it, Answer it, Beat it: the rebuke, a short verse, then the
    /// declaration, each on its own line. Empty parts are left out.
    static func body(rebuke: String, verse: String, declaration: String) -> String {
        let parts = [
            rebuke.trimmingCharacters(in: .whitespacesAndNewlines),
            shortened(verse, limit: verseCharacterLimit),
            declaration.trimmingCharacters(in: .whitespacesAndNewlines),
        ]
        return parts.filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    static func shortened(_ text: String, limit: Int) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > limit else { return trimmed }
        let cut = trimmed.prefix(limit)
        // End on a whole word when there is one to end on.
        if let lastSpace = cut.lastIndex(of: " ") {
            return String(cut[..<lastSpace]) + "…"
        }
        return String(cut) + "…"
    }

    // MARK: - Center helpers

    private static func removePendingSpeakReminders(center: UNUserNotificationCenter) async {
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(ReminderPlanner.identifierPrefix) }
        if !ids.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    private static func canDeliver(center: UNUserNotificationCenter) async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied, .notDetermined:
            return false
        @unknown default:
            return false
        }
    }
}

/// Runs async jobs one after another, in call order.
private actor SerialRunner {
    private var tail: Task<Void, Never>?

    func run(_ job: @escaping @Sendable () async -> Void) async {
        let previous = tail
        let task = Task {
            await previous?.value
            await job()
        }
        tail = task
        await task.value
    }
}
