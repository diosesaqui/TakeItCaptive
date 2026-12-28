//
//  PaywallViewModel.swift
//  TakeItCaptive
//
//  The paywall's purchase model, from SpeakLife's StormPurchaseModel and the
//  inheritance paywall: it loads the yearly plan and this account's trial
//  eligibility together, so the screen never shows a price or the word
//  "free" it then has to take back (the onlyShowYearly pattern: one plan,
//  annual only). It also owns the $19.99 first-year fallback offer, shown the
//  first time the onboarding paywall is closed and, at most once a day, when
//  the free-limit paywall is closed (`FallbackOfferPolicy`).
//
//  Talks only to the injected SubscriptionService, StorageService,
//  ReminderScheduling and AnalyticsTracking. No StoreKit types here.
//

import Foundation
import Combine
import CaptiveCore

@MainActor
final class PaywallViewModel: ObservableObject {
    enum LoadState: Equatable {
        case loading
        case ready
        case failed
    }

    @Published private(set) var state: LoadState = .loading
    @Published private(set) var offer: PlanOffer?
    @Published private(set) var fallbackOffer: PlanOffer?
    @Published private(set) var isPurchasing = false
    @Published var alertMessage: String?
    @Published var showsFallback = false

    /// Slide content, from what they did in onboarding.
    @Published private(set) var thought: String?
    @Published private(set) var verseText: String?
    @Published private(set) var verseReference: String?
    @Published private(set) var declaration: String?
    @Published private(set) var totalSpoken = 0

    let placement: PaywallPlacement
    private var env: AppEnvironment?
    private var onFinish: (() -> Void)?
    private var viewedLogged = false
    private var finished = false
    /// A purchase or restore is running and will finish the paywall itself.
    private var isHandlingPurchase = false
    private var premiumObserver: AnyCancellable?

    /// The onboarding close shows the fallback offer once ever, across launches.
    static let fallbackShownKey = "paywall.fallbackOfferShown"
    /// When the free-limit close last showed it (seconds since 1970).
    static let fallbackShownAtLimitKey = "paywall.fallbackOfferShownAtLimit"

    init(placement: PaywallPlacement) {
        self.placement = placement
    }

    // MARK: Derived

    var isIntroEligible: Bool { offer?.isIntroEligible == true }

    /// Days of free trial this account gets. 0 when not eligible or when the
    /// intro offer is not a free trial.
    var trialDays: Int {
        guard let offer, offer.isIntroEligible else { return 0 }
        return offer.trialDays ?? 0
    }

    var priceText: String { offer?.displayPrice ?? "" }

    var ctaTitle: String {
        isIntroEligible ? String(localized: "Start my free trial") : String(localized: "Continue")
    }

    /// "Free for 3 days, no payment due today"
    var trialLine: String? {
        guard isIntroEligible else { return nil }
        if trialDays > 0 {
            return String(localized: "Free for \(trialDays) days, no payment due today")
        }
        return offer?.introDescription.map { String(localized: "\($0), no payment due today") }
    }

    /// "3 days free, then $29.99/year. Cancel anytime."
    var finePrint: String {
        guard let offer else { return String(localized: "Cancel anytime.") }
        if offer.isIntroEligible, let intro = offer.introDescription {
            return String(localized: "\(intro), then \(offer.displayPrice)/year. Cancel anytime.")
        }
        return String(localized: "\(offer.displayPrice)/year. Cancel anytime.")
    }

    // MARK: Setup

    func configure(env: AppEnvironment, onFinish: @escaping () -> Void) {
        guard self.env == nil else { return }
        self.env = env
        self.onFinish = onFinish
        premiumObserver = env.subscriptions.premiumChanges.sink { [weak self] _ in
            self?.finishIfPremium()
        }
    }

    /// Never sell to someone who already has access: a code redeemed in the
    /// App Store while the paywall is open closes it.
    private func finishIfPremium() {
        guard !isHandlingPurchase, env?.subscriptions.isSubscribedNow == true else { return }
        showsFallback = false
        finish()
    }

    /// Call from the view's `.task`.
    func load() async {
        guard let env else { return }
        if env.subscriptions.isSubscribedNow {
            finish()
            return
        }
        await loadSlides()
        await loadOffers()
    }

    func retry() {
        Task { await loadOffers() }
    }

    private func loadOffers() async {
        guard let env else { return }
        state = .loading
        let offers = await env.subscriptions.loadOffers()
        // TODO(posthog): a PostHog feature flag picks $29.99 vs $39.99 for the
        // first price test (scored on revenue per paywall view after 1,000
        // views). Ship $29.99 only for now: add the $39.99 product id to
        // ProductID and choose between them here.
        let annual = offers.first { $0.kind == .annual }
        fallbackOffer = offers.first { $0.kind == .fallbackAnnual }
        guard let annual else {
            state = .failed
            env.analytics.track(.paywallLoadFailed(placement: placement))
            return
        }
        offer = annual
        state = .ready
        logViewed()
    }

    private func loadSlides() async {
        guard let env else { return }
        let thoughts = (try? await env.storage.allThoughts()) ?? []
        let first = thoughts.first { $0.isOnboardingCapture }
        totalSpoken = thoughts.reduce(0) { $0 + $1.timesSpoken }
        if let first {
            thought = first.text
            verseText = first.verseText
            verseReference = first.verseReference
            declaration = first.declaration
        } else {
            let language = AppLanguage.current()
            let terrain = (env.settings.settings.topics.first ?? .anxiety).terrain
            guard let pair = env.library.pairs(in: terrain, language: language).first
                    ?? env.library.pairs.first(where: { $0.lines(language) != nil }),
                  let lines = pair.lines(language) else { return }
            verseText = env.bible.verseText(for: pair.reference, language: language)
            verseReference = env.bible.displayReference(pair.reference, language: language)
            declaration = lines.declaration
        }
    }

    private func logViewed() {
        guard !viewedLogged, let offer else { return }
        viewedLogged = true
        env?.analytics.track(.paywallViewed(placement: placement, priceShown: offer.displayPrice,
                                            plan: Self.analyticsPlan(offer), trialEligible: offer.isIntroEligible))
    }

    // MARK: Purchase

    func purchaseMain() {
        guard let offer else { return }
        purchase(offer)
    }

    func purchaseFallback() {
        guard let fallbackOffer else { return }
        purchase(fallbackOffer)
    }

    private func purchase(_ plan: PlanOffer) {
        guard let env, !isPurchasing else { return }
        isPurchasing = true
        isHandlingPurchase = true
        let analyticsPlan = Self.analyticsPlan(plan)
        Task {
            defer {
                isHandlingPurchase = false
                finishIfPremium()
            }
            // Check again before charging anyone.
            guard await !env.subscriptions.isSubscribed else {
                isPurchasing = false
                return
            }
            env.analytics.track(.purchaseStarted(placement: placement, plan: analyticsPlan,
                                                 trialEligible: plan.isIntroEligible))
            let result = await env.subscriptions.purchase(plan)
            isPurchasing = false
            switch result {
            case .pending:
                env.analytics.track(.purchasePending(placement: placement, plan: analyticsPlan))
            case .cancelled:
                env.analytics.track(.purchaseCancelled(placement: placement, plan: analyticsPlan))
            case .failed:
                env.analytics.track(.purchaseFailed(placement: placement, plan: analyticsPlan))
            case .purchased:
                // sub_trial_started / sub_converted come from the transaction.
                break
            }
            switch result {
            case .purchased:
                Haptics.success()
                // The reminder the paywall promises: 24 hours before the
                // trial ends, only when this purchase started one.
                if let trialEnd = await env.subscriptions.trialEndDate() {
                    await env.reminders.scheduleTrialEndingReminder(trialEndsAt: trialEnd)
                }
                // Subscribers get reminders for every active thought.
                await env.rescheduleReminders()
                showsFallback = false
                finish()
            case .pending:
                alertMessage = String(localized: "Your purchase is waiting for approval. You'll have full access as soon as it's approved.")
            case .cancelled:
                break
            case .failed:
                alertMessage = String(localized: "Something went wrong with the App Store. Please try again.")
            }
        }
    }

    func restore() {
        guard let env, !isPurchasing else { return }
        isPurchasing = true
        isHandlingPurchase = true
        Task {
            defer {
                isHandlingPurchase = false
                finishIfPremium()
            }
            let restored = await env.subscriptions.restore()
            isPurchasing = false
            env.analytics.track(.restoreFinished(placement: placement, restored: restored))
            if restored {
                await env.rescheduleReminders()
                finish()
            } else {
                alertMessage = String(localized: "We couldn't find a Take It Captive Premium purchase for this Apple ID.")
            }
        }
    }

    // MARK: Close

    /// The X. Opens the $19.99 first-year offer when `FallbackOfferPolicy`
    /// says so (the first onboarding close; a free-limit close at most once a
    /// day); every other close finishes.
    func close() {
        guard !isPurchasing else { return }
        if !showsFallback, canShowFallback {
            recordFallbackShown()
            env?.analytics.track(.fallbackOfferViewed(placement: placement))
            showsFallback = true
            return
        }
        env?.analytics.track(.paywallClosed(placement: placement, stage: showsFallback ? .fallbackOffer : .paywall))
        finish()
    }

    /// "No thanks" on the offer is the second close.
    func declineFallback() {
        env?.analytics.track(.paywallClosed(placement: placement, stage: .fallbackOffer))
        showsFallback = false
        finish()
    }

    private var canShowFallback: Bool {
        let defaults = UserDefaults.standard
        let lastAtLimit = defaults.object(forKey: Self.fallbackShownAtLimitKey) as? Double
        // Intro offers are one per subscription group: an account that has
        // had the trial cannot get the $19.99 year either, so don't show it.
        return FallbackOfferPolicy.shouldShow(
            placement: placement,
            isSubscribed: env?.subscriptions.isSubscribedNow == true,
            isEligible: fallbackOffer?.isIntroEligible == true,
            shownInOnboarding: defaults.bool(forKey: Self.fallbackShownKey),
            lastShownAtFreeLimit: lastAtLimit.map(Date.init(timeIntervalSince1970:)))
    }

    private func recordFallbackShown() {
        switch placement {
        case .onboarding:
            UserDefaults.standard.set(true, forKey: Self.fallbackShownKey)
        case .allowance:
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.fallbackShownAtLimitKey)
        case .settings, .storm:
            break
        }
    }

    /// The plan as analytics names it.
    private static func analyticsPlan(_ offer: PlanOffer) -> SubscriptionPlan {
        offer.kind == .fallbackAnnual ? .fallback : .annual
    }

    func finish() {
        guard !finished else { return }
        finished = true
        onFinish?()
    }
}
