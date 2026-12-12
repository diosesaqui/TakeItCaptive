import Foundation
import os
import UserNotifications
import CaptiveCore

/// "Storms return": the three local notifications that tell a storm player
/// their sky is darkening (spec, "Storms return: notifications and widget").
///
/// The timing comes from `StormSky.notificationPlan` (pure, tested in
/// CaptiveCore): one notification on the day each threshold passes (24 h
/// gathering, 48 h building, 4 days raging), at the player's chosen hour,
/// then nothing. Every win reschedules, so the pending three always follow
/// the latest `lastSpokenAt`. Identifiers are fixed
/// (`storm-return-gathering` and so on), so a new plan replaces the old one.
///
/// The copy never shames: a returning player is coming back, not failing.
/// No thought text ever goes in a storm notification.
///
/// Storm players get these instead of the daily "speak it again" reminders;
/// `AppEnvironment` does that switch, not this type.
final class StormNotificationService: Sendable {

    /// The notification category of every storm notification. Registered in
    /// `LocalReminderService.registerCategories()` (one call registers all
    /// of the app's categories).
    static let categoryIdentifier = "STORM_RETURN"
    /// The "Speak to it" action on a storm notification.
    static let speakActionIdentifier = "STORM_SPEAK_TO_IT"
    /// `userInfo` key holding the `StormSky.ReturnKind` raw value.
    static let kindKey = "stormReturn"
    /// Groups the storm notifications together in Notification Center.
    static let threadIdentifier = "storm-return"

    private let calendar: Calendar
    private let serial = StormSerialRunner()
    private static let logger = Logger(subsystem: "com.franchiz.takeitcaptive", category: "storm-notifications")

    init(calendar: Calendar = .autoupdatingCurrent) {
        self.calendar = calendar
    }

    /// Replaces the pending storm notifications with a fresh plan from
    /// `progress.lastSpokenAt`. Schedules nothing until the player has played
    /// a storm and won one, while reminders are off in Settings, or while
    /// notifications are not allowed.
    func reschedule(progress: StormProgress, settings: UserSettings) async {
        let calendar = self.calendar
        // Serialized: a win and a settings change could otherwise interleave
        // remove and add and leave the older plan behind.
        await serial.run {
            let center = UNUserNotificationCenter.current()
            await StormNotificationService.removePending(center: center)

            guard let lastSpokenAt = progress.lastSpokenAt else { return }

            // A storm notification already delivered ("Clouds are
            // gathering...") stops being true once the sky is clear again.
            if case .clear = StormSky.state(lastSpokenAt: lastSpokenAt) {
                await StormNotificationService.removeDelivered(center: center)
            }

            guard progress.hasPlayedStorm, settings.remindersEnabled else { return }
            guard await StormNotificationService.canDeliver(center: center) else { return }

            let plan = StormSky.notificationPlan(lastSpokenAt: lastSpokenAt,
                                                 hour: settings.hardestHour,
                                                 now: Date(),
                                                 calendar: calendar)
            var scheduled = 0
            for planned in plan {
                let request = StormNotificationService.request(for: planned, calendar: calendar)
                do {
                    try await center.add(request)
                    scheduled += 1
                } catch {
                    StormNotificationService.logger.error("Adding a storm notification failed")
                }
            }
            let scheduledCount = scheduled
            StormNotificationService.logger.info("Scheduled \(scheduledCount, privacy: .public) storm notifications")
        }
    }

    /// Removes every pending and delivered storm notification (and nothing
    /// else).
    func cancelAll() async {
        await serial.run {
            let center = UNUserNotificationCenter.current()
            await StormNotificationService.removePending(center: center)
            await StormNotificationService.removeDelivered(center: center)
        }
    }

    // MARK: - Building requests

    static func request(for planned: StormSky.PlannedReturn, calendar: Calendar) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Take It Captive")
        content.body = body(for: planned.kind)
        content.sound = .default
        content.categoryIdentifier = categoryIdentifier
        content.threadIdentifier = threadIdentifier
        content.userInfo = [kindKey: planned.kind.rawValue]

        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: planned.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: planned.identifier, content: content, trigger: trigger)
    }

    /// The spec's exact copy, one line per stage. Read when the request is
    /// built, so it follows the app's language at that moment.
    static func body(for kind: StormSky.ReturnKind) -> String {
        switch kind {
        case .gathering:
            return String(localized: "Clouds are gathering over your sky. Speak to them.",
                          comment: "Storm notification, 24 hours after the last storm was broken.")
        case .building:
            return String(localized: "A storm is building. It hasn't won. Open your mouth.",
                          comment: "Storm notification, 48 hours after the last storm was broken.")
        case .raging:
            return String(localized: "The storm is raging, but it still has to obey. Come speak to it.",
                          comment: "Storm notification, 4 days after the last storm was broken. The last one sent.")
        }
    }

    // MARK: - Center helpers

    private static func removePending(center: UNUserNotificationCenter) async {
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(StormSky.notificationIdentifierPrefix) }
        if !ids.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    private static func removeDelivered(center: UNUserNotificationCenter) async {
        let delivered = await center.deliveredNotifications()
        let ids = delivered.map(\.request.identifier).filter { $0.hasPrefix(StormSky.notificationIdentifierPrefix) }
        if !ids.isEmpty {
            center.removeDeliveredNotifications(withIdentifiers: ids)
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
private actor StormSerialRunner {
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
