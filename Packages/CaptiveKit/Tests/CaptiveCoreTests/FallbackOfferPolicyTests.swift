import XCTest
@testable import CaptiveCore

final class FallbackOfferPolicyTests: XCTestCase {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func show(_ placement: PaywallPlacement, subscribed: Bool = false, eligible: Bool = true,
                      shownInOnboarding: Bool = false, lastAtLimit: Date? = nil) -> Bool {
        FallbackOfferPolicy.shouldShow(placement: placement, isSubscribed: subscribed, isEligible: eligible,
                                       shownInOnboarding: shownInOnboarding,
                                       lastShownAtFreeLimit: lastAtLimit, now: now)
    }

    func testOnboardingShowsOnTheFirstCloseOnly() {
        XCTAssertTrue(show(.onboarding))
        XCTAssertFalse(show(.onboarding, shownInOnboarding: true))
    }

    func testFreeLimitShowsEvenAfterOnboardingUsedItsShow() {
        XCTAssertTrue(show(.allowance, shownInOnboarding: true))
    }

    func testFreeLimitShowsAtMostOnceADay() {
        XCTAssertFalse(show(.allowance, lastAtLimit: now.addingTimeInterval(-3600)))
        XCTAssertFalse(show(.allowance, lastAtLimit: now.addingTimeInterval(-23 * 3600)))
        XCTAssertTrue(show(.allowance, lastAtLimit: now.addingTimeInterval(-24 * 3600)))
        XCTAssertTrue(show(.allowance, lastAtLimit: now.addingTimeInterval(-3 * 24 * 3600)))
    }

    func testNeverForSubscribers() {
        XCTAssertFalse(show(.onboarding, subscribed: true))
        XCTAssertFalse(show(.allowance, subscribed: true))
    }

    func testNeverWhenTheAccountCantGetTheIntroPrice() {
        XCTAssertFalse(show(.onboarding, eligible: false))
        XCTAssertFalse(show(.allowance, eligible: false))
    }

    func testNeverFromSettingsOrStorm() {
        XCTAssertFalse(show(.settings))
        XCTAssertFalse(show(.storm))
    }
}
