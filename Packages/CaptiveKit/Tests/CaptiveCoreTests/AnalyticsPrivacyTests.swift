import XCTest
@testable import CaptiveCore

/// The app declares no location, so PostHog's GeoIP lookup must stay off.
final class AnalyticsPrivacyTests: XCTestCase {

    func testGeoIPLookupIsDisabled() {
        XCTAssertEqual(AnalyticsPrivacy.geoIPDisableKey, "$geoip_disable")
        XCTAssertEqual(AnalyticsPrivacy.properties["$geoip_disable"], true)
    }
}
