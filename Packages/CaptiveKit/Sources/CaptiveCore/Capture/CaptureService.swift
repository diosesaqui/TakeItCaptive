import Foundation

/// The core loop: screen, allow, answer, store, count.
///
/// Order inside `submit` is fixed and is the reason this type exists:
/// 1. Safety first. A crisis entry shows the crisis screen, is never stored,
///    never counted, never reaches an answer provider and never a paywall.
/// 2. The free allowance (onboarding's capture is free and never counts).
/// 3. The answer, in the phone's language, skipping library pairs shown in the
///    last 14 days and using the terrains of the user's onboarding topics as
///    the tie-breaker. A decline from Claude comes back as `.declined`: no
///    answer, nothing stored or counted.
///
/// No thought text reaches analytics: only `AnalyticsEvent` cases, which carry
/// terrains, enums and numbers.
public actor CaptureService: CaptureHandling {

    private let safety: SafetyChecking
    private let answers: AnswerProducing
    private let storage: StorageService
    private let entitlements: EntitlementChecking
    private let settings: SettingsStoring
    private let analytics: AnalyticsTracking
    private let now: @Sendable () -> Date
    private let language: @Sendable () -> AppLanguage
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
                language: @escaping @Sendable () -> AppLanguage = { AppLanguage.current() },
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.safety = safety
        self.answers = answers
        self.storage = storage
        self.entitlements = entitlements
        self.settings = settings
        self.analytics = analytics
        self.recentPairWindow = recentPairWindow
        self.language = language
        self.now = now
    }

    // MARK: - CaptureHandling

    public func submit(thought: String, inputMethod: InputMethod, isOnboarding: Bool) async -> CaptureOutcome {
        await submit(thought: thought, inputMethod: inputMethod, isOnboarding: isOnboarding, sort: nil)
    }

    public func submit(thought: String, inputMethod: InputMethod, isOnboarding: Bool,
                       sort: ThoughtSort?) async -> CaptureOutcome {
        let text = thought.trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. Safety, before anything else can run.
        if safety.assess(text) == .crisis {
            reviewSession.noteCrisisShown()
            analytics.track(.safetyScreenShown)
            return .crisis
        }

        let language = self.language()

        // A storage read error must not lock the user out of an answer, so it
        // reads as "no thoughts yet" (fails open).
        let thoughts = (try? await storage.allThoughts()) ?? []
        let postOnboardingCaptures = thoughts.filter { !$0.isOnboardingCapture }.count
        let isFirstCapture = isOnboarding || thoughts.isEmpty

        // 2. Allowance. Onboarding's capture is free and never counts. Every
        // answer handed out counts, spoken or not: counting only spoken
        // captures let someone read answer after answer without holding.
        if !isOnboarding {
            let subscribed = await entitlements.isSubscribed
            let used = max(postOnboardingCaptures, settings.settings.answersGivenAfterOnboarding)
            if !FreeAllowance.canCapture(isSubscribed: subscribed, postOnboardingCaptures: used) {
                analytics.track(.captureSubmitted(terrain: nil, inputMethod: inputMethod,
                                                  isFirstCapture: isFirstCapture, language: language))
                analytics.track(.answerLimitReached(answersUsed: used))
                trackSort(sort, terrain: nil)
                return .needsPaywall
            }
        }

        // 3. Answer.
        let cutoff = now().addingTimeInterval(-recentPairWindow)
        let recentPairIDs = Set(thoughts.filter { $0.createdAt >= cutoff && !$0.pairID.isEmpty }.map(\.pairID))
        let request = AnswerRequest(thought: text,
                                    language: language,
                                    preferredTerrains: settings.settings.topics.map(\.terrain),
                                    excludedPairIDs: recentPairIDs,
                                    verdict: sort?.verdict)
        switch await answers.answer(for: request) {
        case .declined(let message):
            analytics.track(.captureSubmitted(terrain: nil, inputMethod: inputMethod,
                                              isFirstCapture: isFirstCapture, language: language))
            analytics.track(.answerDeclined(language: language))
            trackSort(sort, terrain: nil)
            return .declined(message: message)
        case .answered(let written):
            let answer = written.sorted(as: sort?.verdict)
            if !isOnboarding {
                settings.update { $0.answersGivenAfterOnboarding += 1 }
            }
            analytics.track(.captureSubmitted(terrain: answer.terrain, inputMethod: inputMethod,
                                              isFirstCapture: isFirstCapture, language: answer.language))
            analytics.track(.answerShown(terrain: answer.terrain, source: answer.source,
                                         latencyMs: answer.latencyMs, language: answer.language,
                                         reviewedLines: answer.usedReviewedLines))
            trackSort(sort, terrain: answer.terrain)
            return .answered(answer)
        }
    }

    /// `thought_sorted`, once per sorted submit that got past safety.
    private func trackSort(_ sort: ThoughtSort?, terrain: Terrain?) {
        guard let sort else { return }
        analytics.track(.thoughtSorted(verdict: sort.verdict, testsOpened: sort.testsOpened, terrain: terrain))
    }

    public func completeCapture(_ answer: Answer, holdDurationMs: Int, isOnboarding: Bool) async throws -> SpokenResult {
        let spokenAt = now()
        let record = ThoughtRecord(answer: answer, createdAt: spokenAt, isOnboardingCapture: isOnboarding)
        try await storage.insert(record)
        analytics.track(.declarationSpoken(terrain: record.effectiveTerrain, holdDurationMs: holdDurationMs))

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
        analytics.track(.declarationSpoken(terrain: updated.effectiveTerrain, holdDurationMs: holdDurationMs))
        let totalSpoken = try await storage.totalSpoken()
        return SpokenResult(record: updated, totalSpoken: totalSpoken, captureNumber: 0,
                            showBridgeCard: false, requestReview: nil)
    }

    public func setOvercome(thoughtID: UUID, _ overcome: Bool) async throws {
        try await storage.setOvercome(thoughtID: thoughtID, overcome, at: now())
    }

    @discardableResult
    public func markCameBack(thoughtID: UUID) async throws -> ThoughtRecord {
        let updated = try await storage.recordReturn(thoughtID: thoughtID, at: now())
        analytics.track(.thoughtRecurred(terrain: updated.effectiveTerrain, timesReturned: updated.returnDates.count))
        return updated
    }

    // MARK: - Session

    /// Clears the per-session rating-prompt state (call on a cold launch or
    /// when the app returns after a long time away, if the app wants that).
    public func startNewSession() {
        reviewSession.startNewSession()
    }
}
