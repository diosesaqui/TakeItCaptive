import Foundation
import Combine
import CaptiveCore

/// Settings state and actions. Works only through `SettingsStoring`,
/// `SubscriptionService` and `ReminderScheduling`, never a concrete store.
/// Published values are local copies of `UserSettings`: each setter writes the
/// change to the store first, then reschedules reminders.
@MainActor
final class SettingsViewModel: ObservableObject {
    enum RestoreOutcome: Identifiable, Equatable {
        case restored
        case nothingFound
        var id: Self { self }
    }

    @Published private(set) var remindersEnabled: Bool
    @Published private(set) var hardestHour: Int
    @Published private(set) var remindersPerDay: Int
    /// Morning and evening check-ins (in place of speak-it-again reminders).
    @Published private(set) var checkInsEnabled: Bool
    @Published private(set) var isSubscribed: Bool
    @Published private(set) var isRestoring = false
    @Published var restoreOutcome: RestoreOutcome?
    /// Set when the user turns reminders on but notifications are not allowed.
    @Published var showNotificationsDenied = false

    let analytics: AnalyticsTracking

    private let environment: AppEnvironment
    private var premiumObserver: AnyCancellable?

    init(environment: AppEnvironment) {
        self.environment = environment
        self.analytics = environment.analytics
        let current = environment.settings.settings
        self.remindersEnabled = current.remindersEnabled
        self.hardestHour = current.hardestHour
        self.remindersPerDay = current.remindersPerDay
        self.checkInsEnabled = current.checkInsEnabled
        self.isSubscribed = environment.subscriptions.isSubscribedNow
        premiumObserver = environment.subscriptions.premiumChanges.sink { [weak self] premium in
            self?.isSubscribed = premium
        }
    }

    /// Re-reads the store and the entitlement (on appear, and after the
    /// paywall closes).
    func refresh() {
        let current = environment.settings.settings
        remindersEnabled = current.remindersEnabled
        hardestHour = current.hardestHour
        remindersPerDay = current.remindersPerDay
        checkInsEnabled = current.checkInsEnabled
        isSubscribed = environment.subscriptions.isSubscribedNow
    }

    // MARK: - Reminders

    func setRemindersEnabled(_ enabled: Bool) {
        guard enabled != remindersEnabled else { return }
        remindersEnabled = enabled
        Task {
            if enabled {
                let granted = await environment.reminders.requestAuthorization()
                environment.analytics.track(.reminderPermissionAnswered(placement: .settings,
                                                                        allowTapped: true, granted: granted))
                guard granted else {
                    remindersEnabled = false
                    showNotificationsDenied = true
                    return
                }
            }
            environment.settings.update { $0.remindersEnabled = enabled }
            await environment.rescheduleReminders()
        }
    }

    func setCheckInsEnabled(_ enabled: Bool) {
        guard enabled != checkInsEnabled else { return }
        checkInsEnabled = enabled
        environment.settings.update { $0.checkInsEnabled = enabled }
        reschedule()
    }

    func setHardestHour(_ hour: Int) {
        let clamped = min(max(hour, 0), 23)
        guard clamped != hardestHour else { return }
        hardestHour = clamped
        environment.settings.update { $0.hardestHour = clamped }
        reschedule()
    }

    func setRemindersPerDay(_ count: Int) {
        let range = UserSettings.remindersPerDayRange
        let clamped = min(max(count, range.lowerBound), range.upperBound)
        guard clamped != remindersPerDay else { return }
        remindersPerDay = clamped
        environment.settings.update { $0.remindersPerDay = clamped }
        reschedule()
    }

    // MARK: - Purchases

    func restorePurchases() {
        guard !isRestoring else { return }
        isRestoring = true
        Task {
            let restored = await environment.subscriptions.restore()
            isSubscribed = environment.subscriptions.isSubscribedNow
            isRestoring = false
            restoreOutcome = (restored || isSubscribed) ? .restored : .nothingFound
            if restored {
                Haptics.success()
                // A subscription widens reminders to every active thought.
                await environment.rescheduleReminders()
            }
        }
    }

    // MARK: - Rating

    /// The App Store review page. Nil hides the Rate row.
    let reviewURL: URL? = AppStoreReviewLink.writeReviewURL()

    /// Call when the Rate row is tapped, before opening `reviewURL`.
    func rateAppTapped() {
        analytics.track(.rateAppTapped(placement: .settings))
    }

    // MARK: - Labels

    /// "9 PM" or "21:00", following the user's clock setting.
    static func hourLabel(_ hour: Int) -> String {
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date()) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return String(localized: "Version \(version) (\(build))")
    }

    private func reschedule() {
        Task { await environment.rescheduleReminders() }
    }
}
