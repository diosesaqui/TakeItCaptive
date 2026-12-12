import XCTest
@testable import CaptiveCore

final class PoliciesTests: XCTestCase {

    // MARK: - Free allowance and entitlement

    func testTwoFreeCapturesAfterOnboarding() {
        XCTAssertEqual(FreeAllowance.freeCapturesAfterOnboarding, 1)
        XCTAssertTrue(FreeAllowance.canCapture(isSubscribed: false, postOnboardingCaptures: 0))
        XCTAssertFalse(FreeAllowance.canCapture(isSubscribed: false, postOnboardingCaptures: 1))
        XCTAssertFalse(FreeAllowance.canCapture(isSubscribed: false, postOnboardingCaptures: 2))
        XCTAssertFalse(FreeAllowance.canCapture(isSubscribed: false, postOnboardingCaptures: 50))
    }

    func testSubscribersAreNeverLimited() {
        for count in [0, 2, 3, 500] {
            XCTAssertTrue(FreeAllowance.canCapture(isSubscribed: true, postOnboardingCaptures: count))
        }
        XCTAssertNil(FreeAllowance.remainingFreeCaptures(isSubscribed: true, postOnboardingCaptures: 9))
    }

    func testRemainingFreeCaptures() {
        XCTAssertEqual(FreeAllowance.remainingFreeCaptures(isSubscribed: false, postOnboardingCaptures: 0), 1)
        XCTAssertEqual(FreeAllowance.remainingFreeCaptures(isSubscribed: false, postOnboardingCaptures: 1), 0)
        XCTAssertEqual(FreeAllowance.remainingFreeCaptures(isSubscribed: false, postOnboardingCaptures: 7), 0)
    }

    // MARK: - Bridge card

    func testBridgeShowsAfterThirdAndTenthOnly() {
        let shown = (0...20).filter { BridgePolicy.shouldShowBridge(afterCaptureNumber: $0) }
        XCTAssertEqual(shown, [3, 10])
        XCTAssertEqual(BridgePolicy.placement(afterCaptureNumber: 3), .thirdCapture)
        XCTAssertEqual(BridgePolicy.placement(afterCaptureNumber: 10), .tenthCapture)
        XCTAssertNil(BridgePolicy.placement(afterCaptureNumber: 4))
    }

    // MARK: - Review prompt

    func testReviewScheduleIsOnboardingAndFifthCapture() {
        let policy = ReviewPromptPolicy()
        XCTAssertEqual(policy.placement(afterCaptureNumber: 0, isOnboarding: true), .onboarding)
        XCTAssertEqual(policy.placement(afterCaptureNumber: 5, isOnboarding: false), .fifthCapture)
        for n in [0, 1, 2, 3, 4, 6, 10, 25] {
            XCTAssertNil(policy.placement(afterCaptureNumber: n, isOnboarding: false), "capture \(n)")
        }
    }

    func testNoReviewAfterACrisisThisSession() {
        var policy = ReviewPromptPolicy()
        policy.noteCrisisShown()
        XCTAssertNil(policy.placement(afterCaptureNumber: 0, isOnboarding: true))
        XCTAssertNil(policy.placement(afterCaptureNumber: 5, isOnboarding: false))
        policy.noteNewCaptureStarted()
        XCTAssertNil(policy.placement(afterCaptureNumber: 5, isOnboarding: false), "A crisis rules out the whole session")
    }

    func testNoReviewInTheSameSessionAsTheBridgeCard() {
        var policy = ReviewPromptPolicy()
        policy.noteBridgeCardShown()
        XCTAssertNil(policy.placement(afterCaptureNumber: 5, isOnboarding: false))
        policy.startNewSession()
        XCTAssertEqual(policy.placement(afterCaptureNumber: 5, isOnboarding: false), .fifthCapture)
    }

    func testNoReviewRightAfterPaywallCloseOrFailedPurchase() {
        var policy = ReviewPromptPolicy()
        policy.notePaywallClosed()
        XCTAssertFalse(policy.allows(.fifthCapture))
        policy.noteNewCaptureStarted()
        XCTAssertTrue(policy.allows(.fifthCapture), "Only right after, not for the rest of the session")

        policy.notePurchaseFailed()
        XCTAssertNil(policy.placement(afterCaptureNumber: 5, isOnboarding: false))
        policy.noteNewCaptureStarted()
        XCTAssertEqual(policy.placement(afterCaptureNumber: 5, isOnboarding: false), .fifthCapture)
    }
}
