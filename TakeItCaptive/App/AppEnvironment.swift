import SwiftUI
import CaptiveCore

/// Builds the live services once and hands them to view models. This is the
/// only place concrete implementations are named, so swapping one (for
/// example StoreKit for RevenueCat) touches this file and the new type only.
@MainActor
final class AppEnvironment: ObservableObject {
    let library: AnswerLibrary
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
        let library = (try? AnswerLibrary.bundled()) ?? AnswerLibrary(pairs: [])
        let analytics = AnalyticsService.live()
        let settings = UserDefaultsSettingsStore()
        let storage = CoreDataStorageService.shared
        let subscriptions = StoreKitSubscriptionService(analytics: analytics)
        let safety = SafetyService()
        let answers = AnswerEngine(
            library: library,
            providers: [
                FoundationModelsAnswerProvider(),
                ClaudeProxyAnswerProvider(endpoint: ClaudeProxyAnswerProvider.configuredEndpoint),
                CuratedAnswerProvider(),
            ],
            deadline: 3.0
        )
        self.library = library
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
