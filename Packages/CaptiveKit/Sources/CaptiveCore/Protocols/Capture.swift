import Foundation

/// What happened when the user submitted a thought.
public enum CaptureOutcome: Equatable, Sendable {
    /// Crisis signs. Show the crisis screen. Nothing is stored or counted, and
    /// no paywall may follow.
    case crisis
    /// The free allowance is used up and the user is not subscribed. Show the
    /// paywall with placement `.allowance`. History and counter stay visible.
    case needsPaywall
    /// Show the Answer screen.
    case answered(Answer)
    /// Claude declined to write for this thought (for example a request to
    /// harm someone). Show the calm declined screen with this message. No
    /// fallback answer, nothing stored, nothing counted.
    case declined(message: String)
}

/// What happened when a declaration was spoken.
public struct SpokenResult: Equatable, Sendable {
    public let record: ThoughtRecord
    /// The Home counter after this speaking.
    public let totalSpoken: Int
    /// Post-onboarding captures after this one (0 for a re-speak or onboarding).
    public let captureNumber: Int
    public let showBridgeCard: Bool
    public let requestReview: ReviewPlacement?

    public init(record: ThoughtRecord, totalSpoken: Int, captureNumber: Int,
                showBridgeCard: Bool, requestReview: ReviewPlacement?) {
        self.record = record
        self.totalSpoken = totalSpoken
        self.captureNumber = captureNumber
        self.showBridgeCard = showBridgeCard
        self.requestReview = requestReview
    }
}

/// The core loop. Safety screening happens inside `submit`, first, before the
/// allowance check or any answer provider, so no screen can skip it.
public protocol CaptureHandling: Sendable {
    func submit(thought: String, inputMethod: InputMethod, isOnboarding: Bool) async -> CaptureOutcome
    /// The same, for a thought the user sorted first ("Whose voice is
    /// this?"). Safety still runs first. The answer carries the verdict, and
    /// has no rebuke unless the thought was sorted as not theirs.
    func submit(thought: String, inputMethod: InputMethod, isOnboarding: Bool,
                sort: ThoughtSort?) async -> CaptureOutcome
    /// The first speaking of a new answer: stores the thought and counts it.
    func completeCapture(_ answer: Answer, holdDurationMs: Int, isOnboarding: Bool) async throws -> SpokenResult
    /// Speaking an existing thought again (History or a reminder tap).
    func speakAgain(thoughtID: UUID, holdDurationMs: Int) async throws -> SpokenResult
    func setOvercome(thoughtID: UUID, _ overcome: Bool) async throws
    /// "It came back": one tap when a saved thought returns, instead of
    /// typing it again. Returns the updated thought.
    @discardableResult
    func markCameBack(thoughtID: UUID) async throws -> ThoughtRecord
}
