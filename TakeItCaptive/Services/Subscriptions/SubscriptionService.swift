import Foundation
import Combine
import CaptiveCore

/// A plan as the paywall shows it. StoreKit types stay inside the StoreKit
/// implementation so a RevenueCat version can replace it by touching one file.
struct PlanOffer: Equatable, Identifiable {
    enum Kind: Equatable { case annual, fallbackAnnual }
    let id: String            // App Store product id
    let kind: Kind
    let displayPrice: String  // e.g. "$29.99"
    /// Shown only when the account is eligible for the introductory offer.
    /// Already localized, prices from StoreKit's displayPrice:
    /// "3 days free", "$19.99 for your first year", "3 días gratis".
    let introDescription: String?
    /// Days of free trial when the eligible intro offer is a free trial.
    let trialDays: Int?
    let isIntroEligible: Bool
}

enum PurchaseResult: Equatable {
    case purchased
    case pending
    case cancelled
    case failed(String)
}

/// Subscriptions. v1 implementation: `StoreKitSubscriptionService` (StoreKit 2,
/// no server). Later RevenueCat can implement the same protocol.
@MainActor
protocol SubscriptionService: AnyObject, EntitlementChecking {
    /// Premium now, from verified transactions: an active subscription or the
    /// Lifetime purchase.
    var isSubscribedNow: Bool { get }
    /// `isSubscribedNow` each time it changes, on the main queue. Access can
    /// arrive from outside the app: a redeemed code, an approved purchase.
    var premiumChanges: AnyPublisher<Bool, Never> { get }
    /// Starts listening to `Transaction.updates`. Call once at launch.
    func start()
    func loadOffers() async -> [PlanOffer]
    func purchase(_ offer: PlanOffer) async -> PurchaseResult
    func restore() async -> Bool
    /// When the current free trial ends, if the user is in one.
    func trialEndDate() async -> Date?
}

/// App Store product ids. Create these in App Store Connect (see README).
enum ProductID {
    /// $29.99/year, 3-day free trial introductory offer.
    static let annual = "com.franchiz.takeitcaptive.annual"
    /// $29.99/year with a pay-up-front $19.99 first-year introductory offer.
    /// Shown once, when the onboarding paywall is dismissed.
    static let fallbackAnnual = "com.franchiz.takeitcaptive.annual.fallback"
    /// One-time purchase that unlocks everything for good. Not on the paywall:
    /// `loadOffers` never returns it. People get it with an App Store code.
    static let lifetime = "com.franchiz.takeitcaptive.lifetime"
    static let subscriptionGroup = "Take It Captive Premium"
}
