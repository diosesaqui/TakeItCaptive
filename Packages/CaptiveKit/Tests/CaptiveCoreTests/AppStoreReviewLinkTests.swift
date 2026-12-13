import XCTest
@testable import CaptiveCore

final class AppStoreReviewLinkTests: XCTestCase {

    func testWriteReviewURLForTakeItCaptive() {
        XCTAssertEqual(AppStoreReviewLink.writeReviewURL()?.absoluteString,
                       "https://apps.apple.com/app/id6846272019?action=write-review")
    }

    func testAppIDIsTheNumericAppleID() {
        XCTAssertFalse(AppStoreReviewLink.appID.isEmpty)
        XCTAssertTrue(AppStoreReviewLink.appID.allSatisfy(\.isNumber))
        // SpeakLife's id must never end up here by copy and paste.
        XCTAssertNotEqual(AppStoreReviewLink.appID, "1617492998")
    }

    func testRejectsIdsThatAreNotPlainNumbers() {
        XCTAssertNil(AppStoreReviewLink.writeReviewURL(appID: ""))
        XCTAssertNil(AppStoreReviewLink.writeReviewURL(appID: "com.Franchiz.TakeItCaptive"))
        XCTAssertNil(AppStoreReviewLink.writeReviewURL(appID: "id6846272019"))
        XCTAssertNil(AppStoreReviewLink.writeReviewURL(appID: "684627 2019"))
        XCTAssertNil(AppStoreReviewLink.writeReviewURL(appID: "６８４６"))  // full-width digits
    }

    func testUsesTheGivenId() {
        XCTAssertEqual(AppStoreReviewLink.writeReviewURL(appID: "123")?.absoluteString,
                       "https://apps.apple.com/app/id123?action=write-review")
    }

    func testRateAppTappedEvent() {
        let event = AnalyticsEvent.rateAppTapped(placement: .settings)
        XCTAssertEqual(event.name, "rate_app_tapped")
        XCTAssertEqual(event.properties, ["placement": "settings"])
    }
}
