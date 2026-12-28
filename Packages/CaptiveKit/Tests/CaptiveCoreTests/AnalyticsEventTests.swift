import XCTest
@testable import CaptiveCore

/// The PostHog dashboard ("Take It Captive: growth") reads these exact names
/// and properties. Renaming one breaks a funnel, so they are pinned here.
final class AnalyticsEventTests: XCTestCase {

    func testFunnelEventNames() {
        XCTAssertEqual(AnalyticsEvent.appFirstOpened.name, "app_first_opened")
        XCTAssertEqual(AnalyticsEvent.appOpened(fromBackground: true).name, "app_opened")
        XCTAssertEqual(AnalyticsEvent.onboardingCompleted(subscribed: false).name, "onboarding_completed")
        XCTAssertEqual(AnalyticsEvent.reminderPermissionAnswered(placement: .onboarding, allowTapped: true,
                                                                 granted: false).name,
                       "reminder_permission_answered")
        XCTAssertEqual(AnalyticsEvent.answerLimitReached(answersUsed: 1).name, "answer_limit_reached")
        XCTAssertEqual(AnalyticsEvent.stormLimitReached.name, "storm_limit_reached")
        XCTAssertEqual(AnalyticsEvent.paywallLoadFailed(placement: .onboarding).name, "paywall_load_failed")
        XCTAssertEqual(AnalyticsEvent.paywallClosed(placement: .onboarding, stage: .fallbackOffer).name,
                       "paywall_closed")
        XCTAssertEqual(AnalyticsEvent.purchaseStarted(placement: .allowance, plan: .annual, trialEligible: true).name,
                       "purchase_started")
        XCTAssertEqual(AnalyticsEvent.purchaseCancelled(placement: .allowance, plan: .annual).name,
                       "purchase_cancelled")
        XCTAssertEqual(AnalyticsEvent.purchasePending(placement: .allowance, plan: .annual).name, "purchase_pending")
        XCTAssertEqual(AnalyticsEvent.purchaseFailed(placement: .allowance, plan: .fallback).name, "purchase_failed")
        XCTAssertEqual(AnalyticsEvent.restoreFinished(placement: .settings, restored: true).name, "restore_finished")
        XCTAssertEqual(AnalyticsEvent.subscription(.autoRenewOff, details: nil).name, "sub_auto_renew_off")
        XCTAssertEqual(AnalyticsEvent.subscription(.trialStarted, details: nil).name, "sub_trial_started")
    }

    func testFallbackOfferViewedCarriesThePlacement() {
        XCTAssertEqual(AnalyticsEvent.fallbackOfferViewed(placement: .allowance).name, "fallback_offer_viewed")
        XCTAssertEqual(AnalyticsEvent.fallbackOfferViewed(placement: .allowance).properties,
                       ["placement": "allowance"])
        XCTAssertEqual(AnalyticsEvent.fallbackOfferViewed(placement: .onboarding).properties,
                       ["placement": "onboarding"])
    }

    func testPaywallViewedCarriesPlanAndTrialEligibility() {
        let event = AnalyticsEvent.paywallViewed(placement: .onboarding, priceShown: "$29.99",
                                                 plan: .annual, trialEligible: true)
        XCTAssertEqual(event.properties, ["placement": "onboarding", "price_shown": "$29.99",
                                          "plan": "annual", "trial_eligible": "true"])
    }

    func testSubscriptionEventsCarryPlanPriceAndOffer() {
        let details = SubscriptionDetails(plan: .fallback, productID: "com.franchiz.takeitcaptive.annual.fallback",
                                          price: "19.99", currency: "USD", offer: .introPrice)
        let event = AnalyticsEvent.subscription(.converted, details: details)
        XCTAssertEqual(event.name, "sub_converted")
        XCTAssertEqual(event.properties, ["plan": "fallback",
                                          "product_id": "com.franchiz.takeitcaptive.annual.fallback",
                                          "price": "19.99", "currency": "USD", "offer": "intro_price"])
        XCTAssertEqual(AnalyticsEvent.subscription(.expired, details: nil).properties, [:])
    }

    func testOpenAndPermissionProperties() {
        XCTAssertEqual(AnalyticsEvent.appOpened(fromBackground: false).properties, ["from_background": "false"])
        XCTAssertEqual(AnalyticsEvent.reminderPermissionAnswered(placement: .settings, allowTapped: true,
                                                                 granted: true).properties,
                       ["placement": "settings", "allow_tapped": "true", "granted": "true"])
        XCTAssertEqual(AnalyticsEvent.answerLimitReached(answersUsed: 1).properties, ["answers_used": "1"])
    }
}
