//
//  StoreKitSubscriptionService.swift
//  TakeItCaptive
//
//  Subscriptions on StoreKit 2 directly, no server and no RevenueCat. The
//  only file that names StoreKit types: screens see `PlanOffer` and
//  `PurchaseResult`, so a RevenueCat version replaces this one file.
//
//    - Two auto-renewable yearly products in one group (ProductID).
//    - One non-consumable, ProductID.lifetime, unlocks the same access. It is
//      never offered on the paywall and sends no `sub_*` events.
//    - Only `.verified` transactions are trusted.
//    - `Transaction.updates` is listened to from `start()` (launch).
//    - The entitlement comes from `Transaction.currentEntitlements`.
//    - Trial eligibility per account from `isEligibleForIntroOffer`, so the
//      paywall never says "free" to someone who can't get it.
//    - `sub_*` analytics from the transactions seen: trial started,
//      converted, renewed, refunded (revocationDate), expired.
//
//  Limit to know: without a server, renewals, cancellations and refunds are
//  only seen when the user opens the app. App Store Connect is the source of
//  truth for revenue until RevenueCat or App Store Server Notifications.
//

import Foundation
import Combine
import StoreKit
import CaptiveCore

@MainActor
final class StoreKitSubscriptionService: ObservableObject, SubscriptionService {
    /// Premium access: an active subscription or the Lifetime purchase.
    @Published private(set) var isSubscribedNow = false

    /// Delivered after the value is set, so readers of `isSubscribedNow` agree.
    var premiumChanges: AnyPublisher<Bool, Never> {
        $isSubscribedNow.dropFirst().removeDuplicates().receive(on: DispatchQueue.main).eraseToAnyPublisher()
    }

    private let analytics: AnalyticsTracking
    private let defaults: UserDefaults
    private var products: [String: Product] = [:]
    private var updatesTask: Task<Void, Never>?
    private var started = false

    /// The subscriptions. Lifetime is checked on its own (`PremiumAccess`).
    static let productIDs = [ProductID.annual, ProductID.fallbackAnnual]

    private enum Keys {
        /// Transaction ids already reported, so a replayed update never counts twice.
        static let reported = "storekit.reportedTransactionIDs"
        /// Original transaction ids whose current period is a free trial.
        static let inTrial = "storekit.trialOriginalIDs"
        /// Whether the last check found an active subscription (for `expired`).
        static let wasSubscribed = "storekit.wasSubscribed"
        /// Set when the last change was a refund, so it isn't also reported as expired.
        static let lastLossWasRefund = "storekit.lastLossWasRefund"
        /// Product id of the last active subscription, so `expired` can say which plan.
        static let lastProductID = "storekit.lastProductID"
    }

    init(analytics: AnalyticsTracking, defaults: UserDefaults = .standard) {
        self.analytics = analytics
        self.defaults = defaults
    }

    // MARK: EntitlementChecking

    var isSubscribed: Bool {
        get async {
            await refreshEntitlement()
            return isSubscribedNow
        }
    }

    // MARK: SubscriptionService

    func start() {
        guard !started else { return }
        started = true
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                await self.handle(update)
            }
        }
        Task { [weak self] in
            await self?.refreshEntitlement()
        }
    }

    func loadOffers() async -> [PlanOffer] {
        guard await loadProducts() else { return [] }
        var offers: [PlanOffer] = []
        for id in Self.productIDs {
            guard let product = products[id] else { continue }
            offers.append(await planOffer(for: product))
        }
        return offers
    }

    func purchase(_ offer: PlanOffer) async -> PurchaseResult {
        if products[offer.id] == nil { _ = await loadProducts() }
        guard let product = products[offer.id] else {
            return .failed(String(localized: "This plan isn't available right now."))
        }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    return .failed(String(localized: "The App Store couldn't verify this purchase."))
                }
                await process(transaction)
                await refreshEntitlement()
                return .purchased
            case .pending:
                return .pending
            case .userCancelled:
                return .cancelled
            @unknown default:
                return .cancelled
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    func restore() async -> Bool {
        do {
            try await AppStore.sync()
        } catch {
            // A cancelled sign-in or no network: still check what we have.
        }
        await refreshEntitlement()
        return isSubscribedNow
    }

    func trialEndDate() async -> Date? {
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  Self.productIDs.contains(transaction.productID),
                  transaction.revocationDate == nil else { continue }
            if await isFreeTrial(transaction) {
                return transaction.expirationDate
            }
        }
        return nil
    }

    // MARK: Products

    /// Loads both products once. Returns whether any loaded.
    private func loadProducts() async -> Bool {
        if !products.isEmpty { return true }
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            for product in loaded {
                products[product.id] = product
            }
        } catch {
            return false
        }
        return !products.isEmpty
    }

    private func planOffer(for product: Product) async -> PlanOffer {
        let intro = product.subscription?.introductoryOffer
        var eligible = false
        if let subscription = product.subscription, intro != nil {
            eligible = await subscription.isEligibleForIntroOffer
        }
        return PlanOffer(
            id: product.id,
            kind: product.id == ProductID.fallbackAnnual ? .fallbackAnnual : .annual,
            displayPrice: product.displayPrice,
            introDescription: eligible ? intro.map { Self.describe($0) } : nil,
            trialDays: eligible ? intro.flatMap { Self.freeTrialDays($0) } : nil,
            isIntroEligible: eligible
        )
    }

    /// The free trial's length in days, or nil when the offer is not a free
    /// trial.
    private static func freeTrialDays(_ offer: Product.SubscriptionOffer) -> Int? {
        guard offer.paymentMode == .freeTrial else { return nil }
        return Self.days(in: offer.period) * max(offer.periodCount, 1)
    }

    /// "3 days free" for a free trial (always counted in days),
    /// "$19.99 for your first year" for pay up front. Localized, with plurals
    /// from the String Catalog and the price from StoreKit's displayPrice.
    private static func describe(_ offer: Product.SubscriptionOffer) -> String {
        switch offer.paymentMode {
        case .freeTrial:
            let total = Self.days(in: offer.period) * max(offer.periodCount, 1)
            return String(localized: "\(total) days free")
        case .payUpFront:
            return payUpFrontDescription(price: offer.displayPrice, period: offer.period)
        case .payAsYouGo:
            return payAsYouGoDescription(price: offer.displayPrice, period: offer.period)
        default:
            return offer.displayPrice
        }
    }

    /// "$19.99 for your first year", "$9.99 for your first 3 months".
    private static func payUpFrontDescription(price: String, period: Product.SubscriptionPeriod) -> String {
        let count = period.value
        switch period.unit {
        case .day: return String(localized: "\(price) for your first \(count) days")
        case .week: return String(localized: "\(price) for your first \(count) weeks")
        case .month: return String(localized: "\(price) for your first \(count) months")
        case .year: return String(localized: "\(price) for your first \(count) years")
        @unknown default: return price
        }
    }

    /// "$0.99/month to start", "$2.99 every 3 months to start".
    private static func payAsYouGoDescription(price: String, period: Product.SubscriptionPeriod) -> String {
        let count = period.value
        switch period.unit {
        case .day: return String(localized: "\(price) every \(count) days to start")
        case .week: return String(localized: "\(price) every \(count) weeks to start")
        case .month: return String(localized: "\(price) every \(count) months to start")
        case .year: return String(localized: "\(price) every \(count) years to start")
        @unknown default: return price
        }
    }

    private static func days(in period: Product.SubscriptionPeriod) -> Int {
        switch period.unit {
        case .day: return period.value
        case .week: return period.value * 7
        case .month: return period.value * 30
        case .year: return period.value * 365
        @unknown default: return period.value
        }
    }

    private func isFreeTrial(_ transaction: Transaction) async -> Bool {
        guard transaction.offerType == .introductory else { return false }
        _ = await loadProducts()
        return products[transaction.productID]?.subscription?.introductoryOffer?.paymentMode == .freeTrial
    }

    // MARK: Transactions

    private func handle(_ update: VerificationResult<Transaction>) async {
        // Never trust an unverified transaction.
        guard case .verified(let transaction) = update else { return }
        await process(transaction)
        await refreshEntitlement()
    }

    /// Reports the transaction once, then finishes it.
    private func process(_ transaction: Transaction) async {
        guard Self.productIDs.contains(transaction.productID) else {
            await transaction.finish()
            return
        }
        let original = String(transaction.originalID)
        let isTrial = await isFreeTrial(transaction)
        let details = Self.details(for: transaction, isFreeTrial: isTrial)
        if transaction.revocationDate != nil {
            if markReported("refund-\(transaction.id)") {
                defaults.set(true, forKey: Keys.lastLossWasRefund)
                removeTrial(original)
                analytics.track(.subscription(.refunded, details: details))
            }
        } else if markReported("txn-\(transaction.id)") {
            if isTrial {
                addTrial(original)
                analytics.track(.subscription(.trialStarted, details: details))
            } else if transaction.reason == .renewal {
                // The first paid period after a free trial is the conversion.
                if removeTrial(original) {
                    analytics.track(.subscription(.converted, details: details))
                } else {
                    analytics.track(.subscription(.renewed, details: details))
                }
            } else {
                // A paid start with no trial: not trial-eligible ("Continue"),
                // or the $19.99 first year. Counted as a conversion to paid.
                analytics.track(.subscription(.converted, details: details))
            }
        }
        await transaction.finish()
    }

    /// The entitlement, from verified current entitlements (`PremiumAccess`).
    /// Reports `expired` when an active subscription is found gone (not refunded).
    private func refreshEntitlement() async {
        var purchases: [OwnedPurchase] = []
        let now = Date()
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            let purchase = OwnedPurchase(transaction)
            purchases.append(purchase)
            if Self.access(for: [purchase], now: now).hasSubscription {
                defaults.set(transaction.productID, forKey: Keys.lastProductID)
                await reportAutoRenewOffIfNeeded(transaction)
            }
        }
        let access = Self.access(for: purchases, now: now)
        // The `sub_*` events and their bookkeeping follow the subscription only.
        let active = access.hasSubscription
        let wasSubscribed = defaults.bool(forKey: Keys.wasSubscribed)
        if wasSubscribed && !active {
            if defaults.bool(forKey: Keys.lastLossWasRefund) {
                defaults.set(false, forKey: Keys.lastLossWasRefund)
            } else {
                let lastProduct = defaults.string(forKey: Keys.lastProductID)
                let details = lastProduct.map {
                    SubscriptionDetails(plan: Self.plan(for: $0), productID: $0, price: nil, currency: nil, offer: .standard)
                }
                analytics.track(.subscription(.expired, details: details))
            }
            defaults.removeObject(forKey: Keys.inTrial)
        }
        if active {
            defaults.set(false, forKey: Keys.lastLossWasRefund)
        }
        defaults.set(active, forKey: Keys.wasSubscribed)
        if isSubscribedNow != access.isPremium {
            isSubscribedNow = access.isPremium
        }
    }

    private static func access(for purchases: [OwnedPurchase], now: Date = Date()) -> PremiumAccess {
        PremiumAccess(purchases: purchases, subscriptionIDs: productIDs, lifetimeID: ProductID.lifetime, now: now)
    }

    /// Reports `sub_auto_renew_off` once per subscription period when auto-renew
    /// is off. During a free trial this is a cancelled trial: the person keeps
    /// access until the trial ends, then it won't convert. Seen when the app
    /// is opened, like every other StoreKit change here.
    private func reportAutoRenewOffIfNeeded(_ transaction: Transaction) async {
        guard let status = await transaction.subscriptionStatus,
              case .verified(let renewal) = status.renewalInfo,
              !renewal.willAutoRenew,
              markReported("renew-off-\(transaction.id)") else { return }
        let isTrial = await isFreeTrial(transaction)
        analytics.track(.subscription(.autoRenewOff, details: Self.details(for: transaction, isFreeTrial: isTrial)))
    }

    // MARK: Analytics details

    static func plan(for productID: String) -> SubscriptionPlan {
        productID == ProductID.fallbackAnnual ? .fallback : .annual
    }

    /// Plan, product, what this transaction charged and which offer, for the
    /// `sub_*` events. Store facts only.
    private static func details(for transaction: Transaction, isFreeTrial: Bool) -> SubscriptionDetails {
        let offer: SubscriptionDetails.Offer
        if isFreeTrial {
            offer = .freeTrial
        } else if transaction.offerType == .introductory {
            offer = .introPrice
        } else {
            offer = .standard
        }
        return SubscriptionDetails(
            plan: plan(for: transaction.productID),
            productID: transaction.productID,
            price: transaction.price.map { NSDecimalNumber(decimal: $0).stringValue },
            currency: transaction.currency?.identifier,
            offer: offer
        )
    }

    // MARK: Bookkeeping

    /// Returns true the first time a key is seen. Keeps the last 300.
    private func markReported(_ key: String) -> Bool {
        var seen = defaults.stringArray(forKey: Keys.reported) ?? []
        guard !seen.contains(key) else { return false }
        seen.append(key)
        if seen.count > 300 { seen.removeFirst(seen.count - 300) }
        defaults.set(seen, forKey: Keys.reported)
        return true
    }

    private func addTrial(_ originalID: String) {
        var trials = defaults.stringArray(forKey: Keys.inTrial) ?? []
        guard !trials.contains(originalID) else { return }
        trials.append(originalID)
        defaults.set(trials, forKey: Keys.inTrial)
    }

    @discardableResult
    private func removeTrial(_ originalID: String) -> Bool {
        var trials = defaults.stringArray(forKey: Keys.inTrial) ?? []
        guard let index = trials.firstIndex(of: originalID) else { return false }
        trials.remove(at: index)
        defaults.set(trials, forKey: Keys.inTrial)
        return true
    }
}

private extension OwnedPurchase {
    init(_ transaction: Transaction) {
        self.init(productID: transaction.productID,
                  expirationDate: transaction.expirationDate,
                  revocationDate: transaction.revocationDate)
    }
}
