import Foundation

/// Every analytics event the app sends. Names match SpeakLife's PostHog naming
/// so one dashboard covers both apps. Properties are typed so no free text,
/// and never the thought itself, can reach analytics.
public enum AnalyticsEvent: Equatable, Sendable {
    case onboardingStepViewed(step: Int, name: String)
    /// The app reopened onboarding where they left off after it was closed
    /// partway. `onboarding_step_viewed` for the same step follows.
    case onboardingResumed(step: Int, name: String)
    case onboardingTopicsSelected(topics: [Topic])
    case captureSubmitted(terrain: Terrain?, inputMethod: InputMethod, isFirstCapture: Bool, language: AppLanguage)
    /// `reviewedLines`: a written line failed the house rules or its verse
    /// was not found, and a reviewed line replaced it.
    case answerShown(terrain: Terrain, source: AnswerSource, latencyMs: Int, language: AppLanguage, reviewedLines: Bool)
    /// Claude declined to write for the thought.
    case answerDeclined(language: AppLanguage)
    case declarationSpoken(terrain: Terrain?, holdDurationMs: Int)
    case safetyScreenShown
    case paywallViewed(placement: PaywallPlacement, priceShown: String, plan: SubscriptionPlan, trialEligible: Bool)
    /// The App Store plans didn't load, so the paywall showed its retry state.
    case paywallLoadFailed(placement: PaywallPlacement)
    case fallbackOfferViewed
    /// The X on the paywall or "No thanks" on the fallback offer, when it
    /// closes the paywall (not the first onboarding close, which opens the
    /// fallback offer and logs `fallback_offer_viewed`).
    case paywallClosed(placement: PaywallPlacement, stage: PaywallStage)
    /// The buy button was tapped and Apple's purchase sheet is opening.
    case purchaseStarted(placement: PaywallPlacement, plan: SubscriptionPlan, trialEligible: Bool)
    /// Closed Apple's purchase sheet without buying.
    case purchaseCancelled(placement: PaywallPlacement, plan: SubscriptionPlan)
    /// Waiting for approval (Ask to Buy, a payment check).
    case purchasePending(placement: PaywallPlacement, plan: SubscriptionPlan)
    /// The App Store returned an error or an unverified purchase.
    case purchaseFailed(placement: PaywallPlacement, plan: SubscriptionPlan)
    case restoreFinished(placement: PaywallPlacement, restored: Bool)
    /// From StoreKit transactions. `details` says which plan and what was
    /// charged; nil only when no transaction is at hand (an expiry found later).
    case subscription(SubscriptionEventKind, details: SubscriptionDetails?)
    // App lifecycle (PostHog's own lifecycle capture is off)
    /// Once per install, the first time the app opens.
    case appFirstOpened
    /// Every launch and every return from the background.
    case appOpened(fromBackground: Bool)
    // Onboarding and allowance
    /// Onboarding is done for good (after the paywall, bought or not).
    case onboardingCompleted(subscribed: Bool)
    /// The answer to the notifications question. `allowTapped` is false when
    /// they chose "not now" and iOS was never asked.
    case reminderPermissionAnswered(placement: PermissionPlacement, allowTapped: Bool, granted: Bool)
    /// A free user asked for an answer past the free allowance; the paywall opens next.
    case answerLimitReached(answersUsed: Int)
    /// A free player's daily storm is used; the paywall opens next.
    case stormLimitReached
    case speaklifeBridgeTapped(placement: BridgePlacement)
    case reminderOpened
    case reviewPromptRequested(placement: ReviewPlacement)
    /// The "Rate Take It Captive" row was tapped and the App Store review
    /// page is opening. Apple doesn't say whether a review was left.
    case rateAppTapped(placement: RateAppPlacement)
    // Storm mode
    case stormStarted(source: StormSource, category: StormCategory, entry: StormEntry, isComeback: Bool)
    /// One lightning strike, by loudness band.
    case strike(band: LoudnessBand)
    case stormWon(score: Int, secondsLeft: Int, strikes: Int, isComeback: Bool)
    case stormLost(strikes: Int, strikesNeeded: Int)
    case widgetTapped(sky: String)
    case stormNotificationOpened(kind: String)
    // Discernment
    /// A thought sorted before its answer ("Whose voice is this?").
    /// `terrain` is nil when no answer followed (paywall, decline).
    case thoughtSorted(verdict: VoiceVerdict, testsOpened: Bool, terrain: Terrain?)
    /// "It came back" tapped on a saved thought.
    case thoughtRecurred(terrain: Terrain?, timesReturned: Int)
    /// A thought caught for later (Quick Catch). Never its text.
    case thoughtCaught(entry: CatchEntry)
    /// A check-in opened on Home (from its card or its notification).
    case checkinStarted(slot: CheckInSlot)
    /// A check-in's last question answered. `itemsAnswered`: questions
    /// answered yes (something was talking, or a thought came back).
    case checkinCompleted(slot: CheckInSlot, itemsAnswered: Int)
    /// A check-in question on Home answered ("Is your body talking to you?").
    case checkinQuestionAnswered(slot: CheckInSlot, question: GateQuestion, reply: GateReply)

    public enum SubscriptionEventKind: String, Sendable {
        case trialStarted = "trial_started"
        case converted
        case renewed
        case refunded
        case expired
        /// Auto-renew was turned off (in a trial, this is a cancelled trial).
        case autoRenewOff = "auto_renew_off"
    }

    public var name: String {
        switch self {
        case .onboardingStepViewed: return "onboarding_step_viewed"
        case .onboardingResumed: return "onboarding_resumed"
        case .onboardingTopicsSelected: return "onboarding_topics_selected"
        case .captureSubmitted: return "capture_submitted"
        case .answerShown: return "answer_shown"
        case .answerDeclined: return "answer_declined"
        case .declarationSpoken: return "declaration_spoken"
        case .safetyScreenShown: return "safety_screen_shown"
        case .paywallViewed: return "paywall_viewed"
        case .paywallLoadFailed: return "paywall_load_failed"
        case .fallbackOfferViewed: return "fallback_offer_viewed"
        case .paywallClosed: return "paywall_closed"
        case .purchaseStarted: return "purchase_started"
        case .purchaseCancelled: return "purchase_cancelled"
        case .purchasePending: return "purchase_pending"
        case .purchaseFailed: return "purchase_failed"
        case .restoreFinished: return "restore_finished"
        case .subscription(let kind, _): return "sub_\(kind.rawValue)"
        case .appFirstOpened: return "app_first_opened"
        case .appOpened: return "app_opened"
        case .onboardingCompleted: return "onboarding_completed"
        case .reminderPermissionAnswered: return "reminder_permission_answered"
        case .answerLimitReached: return "answer_limit_reached"
        case .stormLimitReached: return "storm_limit_reached"
        case .speaklifeBridgeTapped: return "speaklife_bridge_tapped"
        case .reminderOpened: return "reminder_opened"
        case .reviewPromptRequested: return "review_prompt_requested"
        case .rateAppTapped: return "rate_app_tapped"
        case .stormStarted: return "storm_started"
        case .strike: return "strike"
        case .stormWon: return "storm_won"
        case .stormLost: return "storm_lost"
        case .widgetTapped: return "widget_tapped"
        case .stormNotificationOpened: return "storm_notification_opened"
        case .thoughtSorted: return "thought_sorted"
        case .thoughtRecurred: return "thought_recurred"
        case .thoughtCaught: return "thought_caught"
        case .checkinStarted: return "checkin_started"
        case .checkinCompleted: return "checkin_completed"
        case .checkinQuestionAnswered: return "checkin_question_answered"
        }
    }

    /// Only enums, numbers and fixed strings. Never user text.
    public var properties: [String: String] {
        switch self {
        case let .onboardingStepViewed(step, name),
             let .onboardingResumed(step, name):
            return ["step_number": String(step), "step_name": name]
        case let .onboardingTopicsSelected(topics):
            return ["topics": topics.map(\.rawValue).joined(separator: ",")]
        case let .captureSubmitted(terrain, method, isFirst, language):
            var p = ["input_method": method.rawValue, "is_first_capture": String(isFirst),
                     "language": language.rawValue]
            if let terrain { p["terrain"] = terrain.rawValue }
            return p
        case let .answerShown(terrain, source, latency, language, reviewedLines):
            return ["terrain": terrain.rawValue, "source": source.rawValue,
                    "latency_ms": String(latency), "language": language.rawValue,
                    "reviewed_lines": reviewedLines ? "yes" : "no"]
        case let .answerDeclined(language):
            return ["language": language.rawValue]
        case let .declarationSpoken(terrain, hold):
            var p = ["hold_duration_ms": String(hold)]
            if let terrain { p["terrain"] = terrain.rawValue }
            return p
        case .safetyScreenShown, .fallbackOfferViewed, .reminderOpened, .appFirstOpened, .stormLimitReached:
            return [:]
        case let .paywallViewed(placement, price, plan, trialEligible):
            return ["placement": placement.rawValue, "price_shown": price, "plan": plan.rawValue,
                    "trial_eligible": String(trialEligible)]
        case let .paywallLoadFailed(placement):
            return ["placement": placement.rawValue]
        case let .paywallClosed(placement, stage):
            return ["placement": placement.rawValue, "stage": stage.rawValue]
        case let .purchaseStarted(placement, plan, trialEligible):
            return ["placement": placement.rawValue, "plan": plan.rawValue, "trial_eligible": String(trialEligible)]
        case let .purchaseCancelled(placement, plan),
             let .purchasePending(placement, plan),
             let .purchaseFailed(placement, plan):
            return ["placement": placement.rawValue, "plan": plan.rawValue]
        case let .restoreFinished(placement, restored):
            return ["placement": placement.rawValue, "restored": String(restored)]
        case let .subscription(_, details):
            return details?.properties ?? [:]
        case let .appOpened(fromBackground):
            return ["from_background": String(fromBackground)]
        case let .onboardingCompleted(subscribed):
            return ["subscribed": String(subscribed)]
        case let .reminderPermissionAnswered(placement, allowTapped, granted):
            return ["placement": placement.rawValue, "allow_tapped": String(allowTapped), "granted": String(granted)]
        case let .answerLimitReached(answersUsed):
            return ["answers_used": String(answersUsed)]
        case let .speaklifeBridgeTapped(placement):
            return ["placement": placement.rawValue]
        case let .reviewPromptRequested(placement):
            return ["placement": placement.rawValue]
        case let .rateAppTapped(placement):
            return ["placement": placement.rawValue]
        case let .stormStarted(source, category, entry, isComeback):
            return ["source": source.rawValue, "storm": category.rawValue, "entry": entry.rawValue,
                    "is_comeback": String(isComeback)]
        case let .strike(band):
            return ["loudness_band": band.name]
        case let .stormWon(score, secondsLeft, strikes, isComeback):
            return ["score": String(score), "seconds_left": String(secondsLeft), "strikes": String(strikes),
                    "is_comeback": String(isComeback)]
        case let .stormLost(strikes, needed):
            return ["strikes": String(strikes), "strikes_needed": String(needed)]
        case let .widgetTapped(sky):
            return ["sky": sky]
        case let .stormNotificationOpened(kind):
            return ["kind": kind]
        case let .thoughtSorted(verdict, testsOpened, terrain):
            var p = ["verdict": verdict.rawValue, "tests_opened": String(testsOpened)]
            if let terrain { p["terrain"] = terrain.rawValue }
            return p
        case let .thoughtRecurred(terrain, timesReturned):
            var p = ["times_returned": String(timesReturned)]
            if let terrain { p["terrain"] = terrain.rawValue }
            return p
        case let .thoughtCaught(entry):
            return ["entry": entry.rawValue]
        case let .checkinStarted(slot):
            return ["slot": slot.rawValue]
        case let .checkinCompleted(slot, itemsAnswered):
            return ["slot": slot.rawValue, "items_answered": String(itemsAnswered)]
        case let .checkinQuestionAnswered(slot, question, reply):
            return ["slot": slot.rawValue, "question": question.rawValue, "answer": reply.rawValue]
        }
    }
}

/// Which yearly plan (analytics `plan`).
public enum SubscriptionPlan: String, Equatable, Sendable {
    /// $29.99/year with the 3-day free trial.
    case annual
    /// $29.99/year with the $19.99 first-year offer.
    case fallback
}

/// Which part of the paywall was closed (analytics `stage`).
public enum PaywallStage: String, Equatable, Sendable {
    case paywall
    case fallbackOffer = "fallback_offer"
}

/// Where the notifications question was asked (analytics `placement`).
public enum PermissionPlacement: String, Equatable, Sendable {
    case onboarding
    case settings
}

/// The store facts on a `sub_*` event. Product ids, prices and currency
/// codes only: never anything the person wrote.
public struct SubscriptionDetails: Equatable, Sendable {
    public enum Offer: String, Equatable, Sendable {
        case freeTrial = "free_trial"
        /// A paid introductory price, like the $19.99 first year.
        case introPrice = "intro_price"
        /// The regular price (a renewal, or a paid start with no offer).
        case standard = "none"
    }

    public let plan: SubscriptionPlan
    public let productID: String
    /// What this transaction charged, as a plain number ("29.99", "0" for
    /// a free trial). Nil when StoreKit doesn't say.
    public let price: String?
    /// ISO currency code, e.g. "USD".
    public let currency: String?
    public let offer: Offer

    public init(plan: SubscriptionPlan, productID: String, price: String?, currency: String?, offer: Offer) {
        self.plan = plan
        self.productID = productID
        self.price = price
        self.currency = currency
        self.offer = offer
    }

    var properties: [String: String] {
        var p = ["plan": plan.rawValue, "product_id": productID, "offer": offer.rawValue]
        if let price { p["price"] = price }
        if let currency { p["currency"] = currency }
        return p
    }
}
