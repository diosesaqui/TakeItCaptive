import Foundation

/// When to ask for an App Store rating (Apple's native prompt only, no filter
/// screen): right after the onboarding "Beat it" moment, and once more after
/// the 5th post-onboarding capture.
///
/// Never ask after a crisis entry, right after the paywall is closed or a
/// purchase fails, or in the same session as the SpeakLife card. Those are
/// per-session facts, so this is a small value type the app (and
/// `CaptureService`) holds for the session and updates as things happen.
///
/// Apple shows the prompt at most 3 times a year and may skip it, so the app
/// requests and moves on; it tracks `review_prompt_requested` when it does.
public struct ReviewPromptPolicy: Equatable, Sendable {

    /// The post-onboarding capture that earns the second request.
    public static let secondChanceCaptureNumber = 5

    public private(set) var crisisShownThisSession = false
    public private(set) var bridgeCardShownThisSession = false
    public private(set) var paywallJustClosed = false
    public private(set) var purchaseJustFailed = false

    public init() {}

    // MARK: - Events

    public mutating func noteCrisisShown() { crisisShownThisSession = true }
    public mutating func noteBridgeCardShown() { bridgeCardShownThisSession = true }
    public mutating func notePaywallClosed() { paywallJustClosed = true }
    public mutating func notePurchaseFailed() { purchaseJustFailed = true }

    /// "Right after" a paywall close or failed purchase lasts until the user
    /// does something else. Call when a new capture starts.
    public mutating func noteNewCaptureStarted() {
        paywallJustClosed = false
        purchaseJustFailed = false
    }

    /// A new app session (for example a cold launch) clears everything.
    public mutating func startNewSession() { self = ReviewPromptPolicy() }

    // MARK: - Decisions

    /// False while anything this session rules a request out.
    public var isAllowedNow: Bool {
        !crisisShownThisSession && !bridgeCardShownThisSession && !paywallJustClosed && !purchaseJustFailed
    }

    /// The placement to request after a speaking, or nil for none.
    /// - Parameters:
    ///   - captureNumber: post-onboarding captures after this one (0 for
    ///     onboarding or a re-speak).
    ///   - isOnboarding: the first capture, inside onboarding.
    public func placement(afterCaptureNumber captureNumber: Int, isOnboarding: Bool) -> ReviewPlacement? {
        Self.basePlacement(afterCaptureNumber: captureNumber, isOnboarding: isOnboarding).flatMap { allows($0) ? $0 : nil }
    }

    /// Whether a placement may be requested now.
    public func allows(_ placement: ReviewPlacement) -> Bool { isAllowedNow }

    /// The schedule alone, before the session rules.
    public static func basePlacement(afterCaptureNumber captureNumber: Int, isOnboarding: Bool) -> ReviewPlacement? {
        if isOnboarding { return .onboarding }
        return captureNumber == secondChanceCaptureNumber ? .fifthCapture : nil
    }
}
