import Foundation

/// Every analytics event the app sends. Names match SpeakLife's PostHog naming
/// so one dashboard covers both apps. Properties are typed so no free text,
/// and never the thought itself, can reach analytics.
public enum AnalyticsEvent: Equatable, Sendable {
    case onboardingStepViewed(step: Int, name: String)
    case onboardingTopicsSelected(topics: [Topic])
    case captureSubmitted(topic: Topic?, inputMethod: InputMethod, isFirstCapture: Bool)
    case answerShown(topic: Topic, tailored: Bool, latencyMs: Int, source: AnswerSource)
    case declarationSpoken(topic: Topic, holdDurationMs: Int)
    case safetyScreenShown
    case paywallViewed(placement: PaywallPlacement, priceShown: String)
    case fallbackOfferViewed
    case subscription(SubscriptionEventKind)
    case speaklifeBridgeTapped(placement: BridgePlacement)
    case reminderOpened
    case reviewPromptRequested(placement: ReviewPlacement)

    public enum SubscriptionEventKind: String, Sendable {
        case trialStarted = "trial_started"
        case converted
        case renewed
        case refunded
        case expired
    }

    public var name: String {
        switch self {
        case .onboardingStepViewed: return "onboarding_step_viewed"
        case .onboardingTopicsSelected: return "onboarding_topics_selected"
        case .captureSubmitted: return "capture_submitted"
        case .answerShown: return "answer_shown"
        case .declarationSpoken: return "declaration_spoken"
        case .safetyScreenShown: return "safety_screen_shown"
        case .paywallViewed: return "paywall_viewed"
        case .fallbackOfferViewed: return "fallback_offer_viewed"
        case .subscription(let kind): return "sub_\(kind.rawValue)"
        case .speaklifeBridgeTapped: return "speaklife_bridge_tapped"
        case .reminderOpened: return "reminder_opened"
        case .reviewPromptRequested: return "review_prompt_requested"
        }
    }

    /// Only enums, numbers and fixed strings. Never user text.
    public var properties: [String: String] {
        switch self {
        case let .onboardingStepViewed(step, name):
            return ["step_number": String(step), "step_name": name]
        case let .onboardingTopicsSelected(topics):
            return ["topics": topics.map(\.rawValue).joined(separator: ",")]
        case let .captureSubmitted(topic, method, isFirst):
            var p = ["input_method": method.rawValue, "is_first_capture": String(isFirst)]
            if let topic { p["topic"] = topic.rawValue }
            return p
        case let .answerShown(topic, tailored, latency, source):
            return ["topic": topic.rawValue, "tailored": tailored ? "yes" : "no",
                    "latency_ms": String(latency), "source": source.rawValue]
        case let .declarationSpoken(topic, hold):
            return ["topic": topic.rawValue, "hold_duration_ms": String(hold)]
        case .safetyScreenShown, .fallbackOfferViewed, .reminderOpened, .subscription:
            return [:]
        case let .paywallViewed(placement, price):
            return ["placement": placement.rawValue, "price_shown": price]
        case let .speaklifeBridgeTapped(placement):
            return ["placement": placement.rawValue]
        case let .reviewPromptRequested(placement):
            return ["placement": placement.rawValue]
        }
    }
}
