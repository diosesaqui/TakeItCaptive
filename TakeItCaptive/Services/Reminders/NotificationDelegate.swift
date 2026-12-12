import Foundation
import UserNotifications
import CaptiveCore

/// Receives notification taps and foreground deliveries.
///
/// Setup (app entry, owned by the app-shell engineer):
/// 1. In the `App`'s `init`, call `NotificationDelegate.shared.install()`.
///    It must run before launch finishes, or a tap that cold-launches the app
///    is delivered to no one.
/// 2. Once the router and environment exist (for example in the root view's
///    `.task`), set:
///        NotificationDelegate.shared.analytics = environment.analytics
///        NotificationDelegate.shared.onOpenReminder = { id in
///            router.openReminder(thoughtID: id)
///        }
///    A tap that arrives before `onOpenReminder` is set is buffered and
///    delivered the moment it is set, so cold launches from a reminder work.
///
/// `onOpenReminder` and `analytics` are main-actor state: set them from the
/// main actor (SwiftUI `App`, views and their `.task` already are).
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    // @unchecked Sendable: the mutable state below is isolated to the main
    // actor; the delegate callbacks only read the notification and hop there.

    static let shared = NotificationDelegate()

    /// Called on the main actor with the thought id of a tapped "speak it
    /// again" reminder (default tap or the "Speak it now" action).
    @MainActor var onOpenReminder: ((UUID) -> Void)? {
        didSet { deliverPendingIfPossible() }
    }

    @MainActor var analytics: AnalyticsTracking? {
        didSet { trackPendingIfPossible() }
    }

    /// A tap that arrived before `onOpenReminder` was set. Only the latest is
    /// kept: it is the one the user just tapped.
    @MainActor private var pendingThoughtID: UUID?
    /// Opens that happened before `analytics` was set.
    @MainActor private var untrackedOpens = 0

    private override init() {
        super.init()
    }

    /// Makes this the notification center's delegate and registers the
    /// "Speak it again" category. Call once from the `App`'s `init`.
    func install() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        LocalReminderService.registerCategories()
    }

    // MARK: - UNUserNotificationCenterDelegate

    /// Show reminders as banners even while the app is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let thoughtID = NotificationDelegate.speakReminderThoughtID(
            requestIdentifier: response.notification.request.identifier,
            categoryIdentifier: response.notification.request.content.categoryIdentifier,
            userInfo: response.notification.request.content.userInfo,
            actionIdentifier: response.actionIdentifier
        )
        // Hand off first, then let the system go: the open runs on the main
        // actor right after.
        if let thoughtID {
            Task { @MainActor in
                self.open(thoughtID: thoughtID)
            }
        }
        completionHandler()
    }

    // MARK: - Parsing

    /// The thought id when the response is a tap (or "Speak it now") on a
    /// "speak it again" reminder; nil for the trial reminder, a dismiss, or a
    /// malformed payload.
    static func speakReminderThoughtID(requestIdentifier: String,
                                       categoryIdentifier: String,
                                       userInfo: [AnyHashable: Any],
                                       actionIdentifier: String) -> UUID? {
        let isSpeakReminder = categoryIdentifier == LocalReminderService.speakCategoryIdentifier
            || requestIdentifier.hasPrefix(ReminderPlanner.identifierPrefix)
        guard isSpeakReminder else { return nil }
        let isOpen = actionIdentifier == UNNotificationDefaultActionIdentifier
            || actionIdentifier == LocalReminderService.speakNowActionIdentifier
        guard isOpen else { return nil }
        guard let raw = userInfo[LocalReminderService.thoughtIDKey] as? String else { return nil }
        return UUID(uuidString: raw)
    }

    // MARK: - Main actor

    @MainActor private func open(thoughtID: UUID) {
        if let analytics {
            analytics.track(.reminderOpened)
        } else {
            untrackedOpens += 1
        }
        if let onOpenReminder {
            onOpenReminder(thoughtID)
        } else {
            pendingThoughtID = thoughtID
        }
    }

    @MainActor private func deliverPendingIfPossible() {
        guard let onOpenReminder, let thoughtID = pendingThoughtID else { return }
        pendingThoughtID = nil
        onOpenReminder(thoughtID)
    }

    @MainActor private func trackPendingIfPossible() {
        guard let analytics, untrackedOpens > 0 else { return }
        for _ in 0..<untrackedOpens {
            analytics.track(.reminderOpened)
        }
        untrackedOpens = 0
    }
}
