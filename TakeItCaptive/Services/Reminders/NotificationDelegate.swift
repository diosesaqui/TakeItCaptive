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
///        NotificationDelegate.shared.onOpenStorm = { kind in
///            router.startStorm(StormLaunch(kind: .lastStorm, entry: .notification))
///        }
///    A tap that arrives before its handler is set is buffered and delivered
///    the moment the handler is set, so cold launches from a reminder or a
///    storm notification work.
///
/// `onOpenReminder`, `onOpenStorm` and `analytics` are main-actor state: set
/// them from the main actor (SwiftUI `App`, views and their `.task` already
/// are).
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    // @unchecked Sendable: the mutable state below is isolated to the main
    // actor; the delegate callbacks only read the notification and hop there.

    static let shared = NotificationDelegate()

    /// Called on the main actor with the thought id of a tapped "speak it
    /// again" reminder (default tap or the "Speak it now" action).
    @MainActor var onOpenReminder: ((UUID) -> Void)? {
        didSet { deliverPendingIfPossible() }
    }

    /// Called on the main actor when a "storms return" notification is
    /// tapped (default tap or the "Speak to it" action), with its
    /// `StormSky.ReturnKind` raw value ("gathering", "building", "raging").
    @MainActor var onOpenStorm: ((String) -> Void)? {
        didSet { deliverPendingStormIfPossible() }
    }

    /// Opens a morning or evening check-in.
    @MainActor var onOpenCheckIn: ((CheckInSlot) -> Void)? {
        didSet { deliverPendingCheckInIfPossible() }
    }

    @MainActor var analytics: AnalyticsTracking? {
        didSet { trackPendingIfPossible() }
    }

    /// A tap that arrived before `onOpenReminder` was set. Only the latest is
    /// kept: it is the one the user just tapped.
    @MainActor private var pendingThoughtID: UUID?
    /// A storm notification tap that arrived before `onOpenStorm` was set.
    /// Only the latest is kept.
    @MainActor private var pendingStormKind: String?
    @MainActor private var pendingCheckIn: CheckInSlot?
    /// Opens that happened before `analytics` was set.
    @MainActor private var untrackedOpens = 0
    /// Storm notification opens (their kinds) that happened before
    /// `analytics` was set.
    @MainActor private var untrackedStormOpens: [String] = []

    private override init() {
        super.init()
    }

    /// Makes this the notification center's delegate and registers the
    /// app's notification categories ("Speak it again" and "storms return").
    /// Call once from the `App`'s `init`.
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
        let request = response.notification.request
        let thoughtID = NotificationDelegate.speakReminderThoughtID(
            requestIdentifier: request.identifier,
            categoryIdentifier: request.content.categoryIdentifier,
            userInfo: request.content.userInfo,
            actionIdentifier: response.actionIdentifier
        )
        let stormKind = NotificationDelegate.stormReturnKind(
            requestIdentifier: request.identifier,
            categoryIdentifier: request.content.categoryIdentifier,
            userInfo: request.content.userInfo,
            actionIdentifier: response.actionIdentifier
        )
        // Hand off first, then let the system go: the open runs on the main
        // actor right after.
        if let thoughtID {
            Task { @MainActor in
                self.open(thoughtID: thoughtID)
            }
        } else if let stormKind {
            Task { @MainActor in
                self.openStorm(kind: stormKind)
            }
        } else if let slot = NotificationDelegate.checkInSlot(
            requestIdentifier: request.identifier,
            userInfo: request.content.userInfo,
            actionIdentifier: response.actionIdentifier
        ) {
            Task { @MainActor in
                self.openCheckIn(slot)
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

    /// The storm's return kind ("gathering", "building", "raging") when the
    /// response is a tap (or "Speak to it") on a "storms return"
    /// notification; nil for any other notification or a dismiss. A storm
    /// notification without a readable kind still opens, as "unknown".
    static func stormReturnKind(requestIdentifier: String,
                                categoryIdentifier: String,
                                userInfo: [AnyHashable: Any],
                                actionIdentifier: String) -> String? {
        let isStorm = categoryIdentifier == StormNotificationService.categoryIdentifier
            || requestIdentifier.hasPrefix(StormSky.notificationIdentifierPrefix)
        guard isStorm else { return nil }
        let isOpen = actionIdentifier == UNNotificationDefaultActionIdentifier
            || actionIdentifier == StormNotificationService.speakActionIdentifier
        guard isOpen else { return nil }
        if let raw = userInfo[StormNotificationService.kindKey] as? String,
           let kind = StormSky.ReturnKind(rawValue: raw) {
            return kind.rawValue
        }
        if requestIdentifier.hasPrefix(StormSky.notificationIdentifierPrefix) {
            let suffix = String(requestIdentifier.dropFirst(StormSky.notificationIdentifierPrefix.count))
            if let kind = StormSky.ReturnKind(rawValue: suffix) {
                return kind.rawValue
            }
        }
        return "unknown"
    }

    /// The check-in a tapped notification opens, or nil.
    static func checkInSlot(requestIdentifier: String,
                            userInfo: [AnyHashable: Any],
                            actionIdentifier: String) -> CheckInSlot? {
        guard requestIdentifier.hasPrefix(CheckInPlanner.identifierPrefix),
              actionIdentifier == UNNotificationDefaultActionIdentifier else { return nil }
        return CheckInPlanner.slot(userInfo: userInfo)
    }

    // MARK: - Main actor

    @MainActor private func openCheckIn(_ slot: CheckInSlot) {
        if let onOpenCheckIn {
            onOpenCheckIn(slot)
        } else {
            pendingCheckIn = slot
        }
    }

    @MainActor private func deliverPendingCheckInIfPossible() {
        guard let onOpenCheckIn, let slot = pendingCheckIn else { return }
        pendingCheckIn = nil
        onOpenCheckIn(slot)
    }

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

    @MainActor private func openStorm(kind: String) {
        if let analytics {
            analytics.track(.stormNotificationOpened(kind: kind))
        } else {
            untrackedStormOpens.append(kind)
        }
        if let onOpenStorm {
            onOpenStorm(kind)
        } else {
            pendingStormKind = kind
        }
    }

    @MainActor private func deliverPendingIfPossible() {
        guard let onOpenReminder, let thoughtID = pendingThoughtID else { return }
        pendingThoughtID = nil
        onOpenReminder(thoughtID)
    }

    @MainActor private func deliverPendingStormIfPossible() {
        guard let onOpenStorm, let kind = pendingStormKind else { return }
        pendingStormKind = nil
        onOpenStorm(kind)
    }

    @MainActor private func trackPendingIfPossible() {
        guard let analytics else { return }
        if untrackedOpens > 0 {
            for _ in 0..<untrackedOpens {
                analytics.track(.reminderOpened)
            }
            untrackedOpens = 0
        }
        if !untrackedStormOpens.isEmpty {
            for kind in untrackedStormOpens {
                analytics.track(.stormNotificationOpened(kind: kind))
            }
            untrackedStormOpens = []
        }
    }
}
