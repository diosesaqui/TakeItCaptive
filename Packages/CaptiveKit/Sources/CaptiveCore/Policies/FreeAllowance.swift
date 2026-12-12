import Foundation

/// The free allowance: the onboarding capture is free and never counts, then
/// one more capture, then the paywall on the next capture attempt.
/// History and the counter stay visible either way.
public enum FreeAllowance {

    /// The one place the limit lives (Franchiz set it to 1 on Dec 12, 2026).
    public static let freeCapturesAfterOnboarding = 1

    /// Whether a new post-onboarding capture may go ahead. Onboarding's capture
    /// is never checked here (`CaptureService` skips the check for it), and a
    /// crisis entry never reaches this point.
    public static func canCapture(isSubscribed: Bool, postOnboardingCaptures: Int) -> Bool {
        isSubscribed || postOnboardingCaptures < freeCapturesAfterOnboarding
    }

    /// Free captures left, for copy such as "1 free capture left". Subscribers
    /// get nil (unlimited).
    public static func remainingFreeCaptures(isSubscribed: Bool, postOnboardingCaptures: Int) -> Int? {
        guard !isSubscribed else { return nil }
        return max(0, freeCapturesAfterOnboarding - postOnboardingCaptures)
    }
}
