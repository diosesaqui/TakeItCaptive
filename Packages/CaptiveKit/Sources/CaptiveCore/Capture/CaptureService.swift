import Foundation

/// The core loop: screen, allow, answer, store, count.
///
/// Order inside `submit` is fixed and is the reason this type exists:
/// 1. Safety first. A crisis entry shows the crisis screen, is never stored,
///    never counted, never reaches an answer provider and never a paywall.
/// 2. The free allowance (onboarding's capture is free and never counts).
/// 3. The answer, skipping pairs shown in the last 14 days and using the
///    user's onboarding topics as the tie-breaker.
///
/// No thought text reaches analytics: only `AnalyticsEvent` cases, which carry
/// topics, enums and numbers.
public actor CaptureService: CaptureHandling {

    private let safety: SafetyChecking
    private let answers: AnswerProducing
    private let storage: StorageService
    private let entitlements: EntitlementChecking
    private let settings: SettingsStoring
    private let analytics: AnalyticsTracking
    private let now: @Sendable () -> Date
    private let recentPairWindow: TimeInterval

    /// Session rules for the rating prompt that this service can see itself
    /// (a crisis entry, a bridge card it asked for). The app applies the rest
    /// (paywall closed, purchase failed) with its own `ReviewPromptPolicy`.
    private var reviewSession = ReviewPromptPolicy()

    public init(safety: SafetyChecking,
                answers: AnswerProducing,
                storage: StorageService,
                entitlements: EntitlementChecking,
                settings: SettingsStoring,
                analytics: AnalyticsTracking,
                recentPairWindow: TimeInterval = 14 * 24 * 3600,
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.safety = safety
        self.answers = answers
        self.storage = storage
        self.entitlements = entitlements
        self.settings = settings
        self.analytics = analytics
        self.recentPairWindow = recentPairWindow
        self.now = now
    }

    // MARK: - CaptureHandling

    public func submit(thought: String, inputMethod: InputMethod, isOnboarding: Bool) async -> CaptureOutcome {
        let text = thought.trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. Safety, before anything else can run.
        if safety.assess(text) == .crisis {
            reviewSession.noteCrisisShown()
            analytics.track(.safetyScreenShown)
            return .crisis
        }

        // A storage read error must not lock the user out of an answer, so it
        // reads as "no thoughts yet" (fails open).
        let thoughts = (try? await storage.allThoughts()) ?? []
        let postOnboardingCaptures = thoughts.filter { !$0.isOnboardingCapture }.count
        let isFirstCapture = isOnboarding || thoughts.isEmpty

        // 2. Allowance. Onboarding's capture is free and never counts.
        if !isOnboarding {
            let subscribed = await entitlements.isSubscribed
            if !FreeAllowance.canCapture(isSubscribed: subscribed, postOnboardingCaptures: postOnboardingCaptures) {
                analytics.track(.captureSubmitted(topic: nil, inputMethod: inputMethod, isFirstCapture: isFirstCapture))
                return .needsPaywall
            }
        }

        // 3. Answer.
        let cutoff = now().addingTimeInterval(-recentPairWindow)
        let recentPairIDs = Set(thoughts.filter { $0.createdAt >= cutoff }.map(\.pairID))
        let request = AnswerRequest(thought: text,
                                    preferredTopics: settings.settings.topics,
                                    excludedPairIDs: recentPairIDs)
        let answer = await answers.answer(for: request)

        analytics.track(.captureSubmitted(topic: answer.pair.topic, inputMethod: inputMethod, isFirstCapture: isFirstCapture))
        analytics.track(.answerShown(topic: answer.pair.topic, tailored: answer.isTailored,
                                     latencyMs: answer.latencyMs, source: answer.source))
        return .answered(answer)
    }

    public func completeCapture(_ answer: Answer, holdDurationMs: Int, isOnboarding: Bool) async throws -> SpokenResult {
        let spokenAt = now()
        let record = ThoughtRecord(answer: answer, createdAt: spokenAt, isOnboardingCapture: isOnboarding)
        try await storage.insert(record)
        analytics.track(.declarationSpoken(topic: record.topic, holdDurationMs: holdDurationMs))

        let thoughts = try await storage.allThoughts()
        let totalSpoken = thoughts.reduce(0) { $0 + $1.timesSpoken }
        let captureNumber = isOnboarding ? 0 : thoughts.filter { !$0.isOnboardingCapture }.count

        let showBridge = !isOnboarding && BridgePolicy.shouldShowBridge(afterCaptureNumber: captureNumber)
        if showBridge { reviewSession.noteBridgeCardShown() }
        let review = reviewSession.placement(afterCaptureNumber: captureNumber, isOnboarding: isOnboarding)

        return SpokenResult(record: record, totalSpoken: totalSpoken, captureNumber: captureNumber,
                            showBridgeCard: showBridge, requestReview: review)
    }

    public func speakAgain(thoughtID: UUID, holdDurationMs: Int) async throws -> SpokenResult {
        let updated = try await storage.recordSpoken(thoughtID: thoughtID, at: now())
        analytics.track(.declarationSpoken(topic: updated.topic, holdDurationMs: holdDurationMs))
        let totalSpoken = try await storage.totalSpoken()
        return SpokenResult(record: updated, totalSpoken: totalSpoken, captureNumber: 0,
                            showBridgeCard: false, requestReview: nil)
    }

    public func setOvercome(thoughtID: UUID, _ overcome: Bool) async throws {
        try await storage.setOvercome(thoughtID: thoughtID, overcome, at: now())
    }

    // MARK: - Session

    /// Clears the per-session rating-prompt state (call on a cold launch or
    /// when the app returns after a long time away, if the app wants that).
    public func startNewSession() {
        reviewSession.startNewSession()
    }
}
