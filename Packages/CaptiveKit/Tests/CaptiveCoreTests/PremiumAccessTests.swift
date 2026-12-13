import XCTest
@testable import CaptiveCore

final class PremiumAccessTests: XCTestCase {
    private let yearly = "com.franchiz.takeitcaptive.annual"
    private let other = "com.franchiz.takeitcaptive.annual.fallback"
    private let lifetime = "com.franchiz.takeitcaptive.lifetime"
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func access(_ purchases: [OwnedPurchase]) -> PremiumAccess {
        PremiumAccess(purchases: purchases, subscriptionIDs: [yearly, other], lifetimeID: lifetime, now: now)
    }

    private func purchase(_ id: String, expires: TimeInterval? = nil, revoked: Bool = false) -> OwnedPurchase {
        OwnedPurchase(productID: id,
                      expirationDate: expires.map { now.addingTimeInterval($0) },
                      revocationDate: revoked ? now.addingTimeInterval(-60) : nil)
    }

    func testNothingOwnedIsNotPremium() {
        XCTAssertFalse(access([]).isPremium)
    }

    func testLifetimeAloneIsPremiumAndNotASubscription() {
        let result = access([purchase(lifetime)])
        XCTAssertTrue(result.isPremium)
        XCTAssertTrue(result.hasLifetime)
        XCTAssertFalse(result.hasSubscription)
    }

    func testLifetimeNeverExpires() {
        let later = now.addingTimeInterval(60 * 60 * 24 * 365 * 50)
        let result = PremiumAccess(purchases: [purchase(lifetime)], subscriptionIDs: [yearly, other],
                                   lifetimeID: lifetime, now: later)
        XCTAssertTrue(result.isPremium)
    }

    func testRefundedLifetimeIsNotPremium() {
        XCTAssertFalse(access([purchase(lifetime, revoked: true)]).isPremium)
    }

    func testActiveSubscriptionIsPremiumWithoutLifetime() {
        for id in [yearly, other] {
            let result = access([purchase(id, expires: 3600)])
            XCTAssertTrue(result.isPremium)
            XCTAssertTrue(result.hasSubscription)
            XCTAssertFalse(result.hasLifetime)
        }
    }

    func testSubscriptionEndsAfterItsExpirationDate() {
        XCTAssertTrue(access([purchase(yearly, expires: 0)]).isPremium)
        XCTAssertFalse(access([purchase(yearly, expires: -1)]).isPremium)
    }

    func testRefundedSubscriptionIsNotPremium() {
        XCTAssertFalse(access([purchase(yearly, expires: 3600, revoked: true)]).isPremium)
    }

    func testLifetimeKeepsPremiumWhenTheSubscriptionIsGone() {
        for gone in [purchase(yearly, expires: -3600), purchase(yearly, expires: 3600, revoked: true)] {
            let result = access([gone, purchase(lifetime)])
            XCTAssertTrue(result.isPremium)
            XCTAssertFalse(result.hasSubscription)
        }
    }

    func testSubscriptionKeepsPremiumWhenLifetimeIsRefunded() {
        let result = access([purchase(lifetime, revoked: true), purchase(yearly, expires: 3600)])
        XCTAssertTrue(result.isPremium)
        XCTAssertFalse(result.hasLifetime)
    }

    func testUnknownProductIsNotPremium() {
        XCTAssertFalse(access([purchase("com.franchiz.takeitcaptive.tip")]).isPremium)
    }
}
