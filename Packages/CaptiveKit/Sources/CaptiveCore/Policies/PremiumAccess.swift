import Foundation

/// A verified App Store transaction, as the premium rule sees it. StoreKit
/// types stay in the app; the app never passes an unverified one.
public struct OwnedPurchase: Equatable, Sendable {
    public let productID: String
    /// When the current period ends. Nil for a one-time purchase.
    public let expirationDate: Date?
    /// Set when the App Store refunded or revoked the purchase.
    public let revocationDate: Date?

    public init(productID: String, expirationDate: Date?, revocationDate: Date?) {
        self.productID = productID
        self.expirationDate = expirationDate
        self.revocationDate = revocationDate
    }
}

/// Who has premium: an active subscription, or the one-time Lifetime purchase
/// (bought, or redeemed with a code). Either one unlocks everything.
public struct PremiumAccess: Equatable, Sendable {
    public let hasSubscription: Bool
    public let hasLifetime: Bool

    public var isPremium: Bool { hasSubscription || hasLifetime }

    public init(purchases: [OwnedPurchase], subscriptionIDs: [String], lifetimeID: String, now: Date = Date()) {
        let valid = purchases.filter { $0.revocationDate == nil }
        hasLifetime = valid.contains { $0.productID == lifetimeID }
        hasSubscription = valid.contains { purchase in
            guard subscriptionIDs.contains(purchase.productID) else { return false }
            guard let expiration = purchase.expirationDate else { return true }
            return expiration >= now
        }
    }
}
