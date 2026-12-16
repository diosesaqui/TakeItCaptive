import Foundation
import os
import UserNotifications
import CaptiveCore

/// The two daily check-in notifications, morning and evening, repeating at
/// the times `CheckInPlanner` picks from the waking window. They carry no
/// thought text and no rebuke, so nothing private shows on a lock screen.
final class CheckInNotificationService: @unchecked Sendable {
    static let categoryIdentifier = "CHECK_IN"

    private static let logger = Logger(subsystem: "com.franchiz.takeitcaptive", category: "checkins")

    /// Replaces both check-ins. Removes them when check-ins or reminders are
    /// off, or notifications aren't allowed.
    func reschedule(settings: UserSettings) async {
        let center = UNUserNotificationCenter.current()
        let ids = CheckInSlot.allCases.map(CheckInPlanner.identifier(for:))
        center.removePendingNotificationRequests(withIdentifiers: ids)

        guard settings.remindersEnabled, settings.checkInsEnabled else { return }
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }

        for slot in CheckInSlot.allCases {
            let minutes = CheckInPlanner.minutes(for: slot, settings: settings)
            var components = DateComponents()
            components.hour = minutes / 60
            components.minute = minutes % 60
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            let request = UNNotificationRequest(identifier: CheckInPlanner.identifier(for: slot),
                                                content: Self.content(for: slot), trigger: trigger)
            do {
                try await center.add(request)
            } catch {
                Self.logger.error("Adding a check-in failed")
            }
        }
    }

    static func content(for slot: CheckInSlot) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        switch slot {
        case .morning:
            content.title = String(localized: "Guard the gate")
            content.body = String(localized: "Your body, your bank account, your thoughts: is anything talking to you? 5 quick questions.")
        case .evening:
            content.title = String(localized: "Review the gate")
            content.body = String(localized: "Did anything come back today? Under a minute.")
        }
        content.sound = .default
        content.categoryIdentifier = categoryIdentifier
        content.threadIdentifier = "checkin"
        content.userInfo = [CheckInPlanner.slotKey: slot.rawValue]
        return content
    }
}

/// When each check-in was last finished, so Home stops offering it that day.
/// Dates only, in the app's own defaults.
final class CheckInProgressStore: @unchecked Sendable {
    static let shared = CheckInProgressStore()

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private static func key(_ slot: CheckInSlot) -> String { "checkin.lastCompleted.\(slot.rawValue)" }

    func lastCompleted(_ slot: CheckInSlot) -> Date? {
        defaults.object(forKey: Self.key(slot)) as? Date
    }

    func markCompleted(_ slot: CheckInSlot, at date: Date = Date()) {
        defaults.set(date, forKey: Self.key(slot))
    }

    /// The check-in Home offers now, if any.
    func suggestedSlot(now: Date = Date()) -> CheckInSlot? {
        CheckInPlanner.suggestedSlot(now: now, lastMorning: lastCompleted(.morning),
                                     lastEvening: lastCompleted(.evening))
    }
}
