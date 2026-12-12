import Foundation
import os
import UserNotifications
import CaptiveCore

/// "Speak it again" reminders and the trial-ending reminder, as local
/// notifications. The timing is decided by `ReminderPlanner` (pure, tested in
/// CaptiveCore); this type only turns the plan into notification requests.
///
/// Lock screen privacy: a reminder shows the verse reference, the declaration
/// and the verse. It never shows the user's own thought text.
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

    /// Registers the "Speak it again" category with its "Speak it now" action.
    /// `setNotificationCategories` replaces every category the app has, so
    /// any future category must be added here, not registered elsewhere.
    static func registerCategories() {
        let speakNow = UNNotificationAction(identifier: speakNowActionIdentifier,
                                            title: "Speak it now",
                                            options: [.foreground])
        let category = UNNotificationCategory(identifier: speakCategoryIdentifier,
                                              actions: [speakNow],
                                              intentIdentifiers: [],
                                              options: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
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
            content.title = "Take It Captive"
            content.body = "Your free trial ends tomorrow. Keep answering every thought, or cancel anytime in Settings."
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
        content.body = body(declaration: thought.declaration, verse: thought.verseText)
        content.sound = .default
        content.categoryIdentifier = speakCategoryIdentifier
        content.threadIdentifier = "speak-\(thought.id.uuidString)"
        content.userInfo = [thoughtIDKey: thought.id.uuidString]

        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger)
    }

    /// The declaration first (it is what the user speaks), then a short verse.
    static func body(declaration: String, verse: String) -> String {
        let excerpt = shortened(verse, limit: verseCharacterLimit)
        if excerpt.isEmpty { return declaration }
        if declaration.isEmpty { return excerpt }
        return "\(declaration)\n\n\(excerpt)"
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
