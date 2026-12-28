import Foundation

/// When the $19.99 first-year offer opens after the paywall's close.
///
/// Onboarding: the first close, once ever (unchanged).
/// Free limit (Dec 2026): every close of the free-limit paywall, at most once
/// a day. In 1.2, people reached the free limit again and again without
/// buying and never saw the offer, because onboarding had used its one show.
/// Settings and storm: never.
///
/// Intro offers are one per subscription group, so an account that has had
/// the trial (or anything else) can't get the $19.99 year: no offer then.
public enum FallbackOfferPolicy {

    /// The least time between two offers at the free limit.
    public static let freeLimitInterval: TimeInterval = 24 * 3600

    public static func shouldShow(placement: PaywallPlacement,
                                  isSubscribed: Bool,
                                  isEligible: Bool,
                                  shownInOnboarding: Bool,
                                  lastShownAtFreeLimit: Date?,
                                  now: Date = Date()) -> Bool {
        guard !isSubscribed, isEligible else { return false }
        switch placement {
        case .onboarding:
            return !shownInOnboarding
        case .allowance:
            guard let last = lastShownAtFreeLimit else { return true }
            return now.timeIntervalSince(last) >= freeLimitInterval
        case .settings, .storm:
            return false
        }
    }
}
