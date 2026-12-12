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

    /// Call from the app's first scene `.task`.
    func launch() async {
        // Parse the Bible for this phone's language before the first answer.
        bible.preload(AppLanguage.current())
        subscriptions.start()
        await rescheduleReminders()
    }

    /// Rolling reminder window: run on launch, after every capture, Overcome
    /// toggle, settings change and purchase.
    func rescheduleReminders() async {
        let thoughts = (try? await storage.allThoughts()) ?? []
        let subscribed = await subscriptions.isSubscribed
        await reminders.reschedule(thoughts: thoughts, settings: settings.settings, isSubscribed: subscribed)
    }
}
