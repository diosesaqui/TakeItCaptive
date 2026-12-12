//
//  PaywallViewModel.swift
//  TakeItCaptive
//
//  The paywall's purchase model, from SpeakLife's StormPurchaseModel and the
//  inheritance paywall: it loads the yearly plan and this account's trial
//  eligibility together, so the screen never shows a price or the word
//  "free" it then has to take back (the onlyShowYearly pattern: one plan,
//  annual only). It also owns the one-time $19.99 fallback offer shown the
//  first time the onboarding paywall is closed.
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

    /// The fallback offer is shown once ever, across launches.
    static let fallbackShownKey = "paywall.fallbackOfferShown"

    init(placement: PaywallPlacement) {
        self.placement = placement
    }

    // MARK: Derived

    var isIntroEligible: Bool { offer?.isIntroEligible == true }

    /// Days of free trial this account gets, read from the offer's
    /// introDescription ("3 days free"). 0 when not eligible.
    var trialDays: Int {
        guard let offer, offer.isIntroEligible, let intro = offer.introDescription else { return 0 }
        return Self.leadingNumber(in: intro) ?? 0
    }

    var priceText: String { offer?.displayPrice ?? "" }

    var ctaTitle: String { isIntroEligible ? "Start my free trial" : "Continue" }

    /// "Free for 3 days, no payment due today"
    var trialLine: String? {
        guard isIntroEligible else { return nil }
        if trialDays > 0 {
            return "Free for \(trialDays) \(trialDays == 1 ? "day" : "days"), no payment due today"
        }
        return offer?.introDescription.map { "\($0), no payment due today" }
    }

    /// "3 days free, then $29.99/year. Cancel anytime."
    var finePrint: String {
        guard let offer else { return "Cancel anytime." }
        if offer.isIntroEligible, let intro = offer.introDescription {
            return "\(intro), then \(offer.displayPrice)/year. Cancel anytime."
        }
        return "\(offer.displayPrice)/year. Cancel anytime."
    }

    // MARK: Setup

    func configure(env: AppEnvironment, onFinish: @escaping () -> Void) {
        guard self.env == nil else { return }
        self.env = env
        self.onFinish = onFinish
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
        env?.analytics.track(.paywallViewed(placement: placement, priceShown: offer.displayPrice))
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
        Task {
            let result = await env.subscriptions.purchase(plan)
            isPurchasing = false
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
                alertMessage = "Your purchase is waiting for approval. You'll have full access as soon as it's approved."
            case .cancelled:
                break
            case .failed:
                alertMessage = "Something went wrong with the App Store. Please try again."
            }
        }
    }

    func restore() {
        guard let env, !isPurchasing else { return }
        isPurchasing = true
        Task {
            let restored = await env.subscriptions.restore()
            isPurchasing = false
            if restored {
                await env.rescheduleReminders()
                finish()
            } else {
                alertMessage = "We couldn't find a subscription on this Apple ID to restore."
            }
        }
    }

    // MARK: Close

    /// The X. In onboarding the first close shows the one-time $19.99
    /// first-year offer (when this account can get it); every other close
    /// finishes.
    func close() {
        guard !isPurchasing else { return }
        if placement == .onboarding, canShowFallback {
            UserDefaults.standard.set(true, forKey: Self.fallbackShownKey)
            env?.analytics.track(.fallbackOfferViewed)
            showsFallback = true
            return
        }
        finish()
    }

    /// "No thanks" on the offer is the second close.
    func declineFallback() {
        showsFallback = false
        finish()
    }

    private var canShowFallback: Bool {
        guard !UserDefaults.standard.bool(forKey: Self.fallbackShownKey) else { return false }
        // Intro offers are one per subscription group: an account that has
        // had the trial cannot get the $19.99 year either, so don't show it.
        guard let fallbackOffer, fallbackOffer.isIntroEligible else { return false }
        return true
    }

    func finish() {
        guard !finished else { return }
        finished = true
        onFinish?()
    }

    // MARK: Helpers

    static func leadingNumber(in text: String) -> Int? {
        let digits = text.drop { !$0.isNumber }.prefix { $0.isNumber }
        return Int(String(digits))
    }
}
