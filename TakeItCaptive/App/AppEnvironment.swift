import Combine
import SwiftUI
import CaptiveCore

/// Builds the live services once and hands them to view models. This is the
/// only place concrete implementations are named, so swapping one (for
/// example StoreKit for RevenueCat) touches this file and the new type only.
@MainActor
final class AppEnvironment: ObservableObject {
    let library: AnswerLibrary
    let bible: BibleService
    let settings: SettingsStoring
    let storage: StorageService
    let safety: SafetyChecking
    let answers: AnswerProducing
    let subscriptions: SubscriptionService
    let reminders: ReminderScheduling
    let analytics: AnalyticsTracking
    let capture: CaptureHandling
    let speech: SpeechTranscribing
    // Storm mode
    let stormLibrary: StormLibrary
    let stormEngine: StormEngine
    let stormProgress: StormProgressStore
    let stormNotifications: StormNotificationService
    // Quick Catch
    let quickCatch: QuickCatchStore
    // Check-ins
    let checkIns: CheckInNotificationService
    let checkInProgress: CheckInProgressStore

    /// Live wiring.
    init() {
        // TODO(content): answer_library_v2.json must ship in the bundle; an
        // empty library still answers (built-in pair) but is a packaging error.
        let library = (try? AnswerLibrary.bundled()) ?? AnswerLibrary(pairs: [])
        let bible = BibleService.shared
        let analytics = AnalyticsService.live()
        let settings = UserDefaultsSettingsStore()
        let storage = CoreDataStorageService.shared
        let subscriptions = StoreKitSubscriptionService(analytics: analytics)
        let safety = SafetyService()
        // Claude through the proxy, then the reviewed library. A new provider
        // is a new type added here.
        let answers = AnswerEngine(
            library: library,
            providers: [
                ClaudeProxyAnswerProvider(endpoint: ClaudeProxyAnswerProvider.configuredEndpoint,
                                          deviceID: AnonymousDeviceID.current()),
                LibraryAnswerProvider(library: library),
            ],
            verses: bible,
            deadline: AnswerEngine.defaultDeadline
        )
        // Storm mode: Claude writes the storm through the same proxy, then
        // the reviewed storm library (storm_library.json).
        // TODO(content): storm_library.json must ship in the bundle; an empty
        // library still plays the built-in storm but is a packaging error.
        let stormLibrary = (try? StormLibrary.bundled()) ?? StormLibrary(storms: [])
        self.stormLibrary = stormLibrary
        self.stormEngine = StormEngine(
            library: stormLibrary,
            providers: [
                ClaudeStormProvider(endpoint: ClaudeProxyAnswerProvider.configuredEndpoint,
                                    deviceID: AnonymousDeviceID.current()),
            ],
            verses: bible
        )
        self.stormProgress = StormProgressStore.shared
        self.stormNotifications = StormNotificationService()
        self.quickCatch = QuickCatchStore.shared
        self.checkIns = CheckInNotificationService()
        self.checkInProgress = CheckInProgressStore.shared
        self.library = library
        self.bible = bible
        self.settings = settings
        self.storage = storage
        self.safety = safety
        self.answers = answers
        self.subscriptions = subscriptions
        self.reminders = LocalReminderService()
        self.analytics = analytics
        self.speech = OnDeviceSpeechTranscriber()
        self.capture = CaptureService(
            safety: safety,
            answers: answers,
            storage: storage,
            entitlements: subscriptions,
            settings: settings,
            analytics: analytics
        )
    }

    // MARK: App opens (analytics)

    /// True until the app is first active, and again after each trip to the
    /// background, so `app_opened` counts real opens and not a pulled-down
    /// Control Center.
    private var openPending = true
    private var hasBeenActive = false
    static let firstOpenTrackedKey = "analytics.firstOpenTracked"

    /// Call on every scene phase change. Tracks `app_first_opened` once per
    /// install (not for someone updating who already finished onboarding)
    /// and `app_opened` on every launch and return from the background.
    func scenePhaseChanged(to phase: ScenePhase) {
        switch phase {
        case .active:
            guard openPending else { return }
            openPending = false
            let defaults = UserDefaults.standard
            if !defaults.bool(forKey: Self.firstOpenTrackedKey) {
                defaults.set(true, forKey: Self.firstOpenTrackedKey)
                if !settings.settings.hasCompletedOnboarding {
                    analytics.track(.appFirstOpened)
                }
            }
            analytics.track(.appOpened(fromBackground: hasBeenActive))
            hasBeenActive = true
            // Catches made by the App Shortcut while the app was closed.
            quickCatch.reportUnreported(to: analytics)
        case .background:
            openPending = true
        default:
            break
        }
    }

    /// Call from the app's first scene `.task`.
    func launch() async {
        // Parse the Bible for this phone's language before the first answer.
        bible.preload(AppLanguage.current())
        subscriptions.start()
        await rescheduleReminders()
        // Access that arrives or ends while the app is open (a redeemed code,
        // a refund) updates the reminders right away.
        premiumObserver = subscriptions.premiumChanges.sink { [weak self] _ in
            Task { @MainActor in await self?.rescheduleReminders() }
        }
    }

    private var premiumObserver: AnyCancellable?

    /// Rolling reminder window: run on launch, after every capture, Overcome
    /// toggle, settings change and purchase.
    ///
    /// Storm mode: once someone has played a storm, the three storm
    /// notifications replace the daily "speak it again" reminders, so nobody
    /// gets two pings a day.
    func rescheduleReminders() async {
        let thoughts = (try? await storage.allThoughts()) ?? []
        let subscribed = await subscriptions.isSubscribed
        let current = settings.settings
        let progress = stormProgress.progress
        var speakSettings = current
        if progress.hasPlayedStorm {
            speakSettings.remindersEnabled = false
        }
        // The morning and evening check-ins replace the repeated "speak it
        // again" reminders while they are on.
        if CheckInPlanner.replacesSpeakReminders(current) {
            speakSettings.remindersEnabled = false
        }
        await reminders.reschedule(thoughts: thoughts, settings: speakSettings, isSubscribed: subscribed)
        await stormNotifications.reschedule(progress: progress, settings: current)
        await checkIns.reschedule(settings: current)
    }
}
