//
//  Topic+Display.swift
//  TakeItCaptive
//
//  The onboarding topics' display text, from the String Catalog. CaptiveCore
//  keeps `Topic` itself (raw values are stored and sent to analytics, so they
//  stay English); the words a person sees live here, in English and Spanish.
//

import Foundation
import CaptiveCore

extension Topic {
    /// The chip label shown in onboarding.
    var displayName: String {
        switch self {
        case .anxiety: return String(localized: "Anxiety", comment: "Onboarding topic chip")
        case .fearOfFuture: return String(localized: "Fear of the future", comment: "Onboarding topic chip")
        case .overthinking: return String(localized: "Overthinking", comment: "Onboarding topic chip")
        case .shame: return String(localized: "Shame", comment: "Onboarding topic chip")
        case .healthWorries: return String(localized: "Health worries", comment: "Onboarding topic chip")
        case .moneyWorries: return String(localized: "Money worries", comment: "Onboarding topic chip")
        case .relationships: return String(localized: "Relationships", comment: "Onboarding topic chip")
        }
    }

    /// The example thought pre-filled on onboarding's "Name it" screen, in
    /// the first person, as it sounds in someone's head. Keep the Spanish in
    /// step with `testOnboardingExampleThoughtsAreClear` in CaptiveCoreTests.
    var exampleThought: String {
        switch self {
        case .anxiety: return String(localized: "I'm afraid something bad is going to happen.")
        case .fearOfFuture: return String(localized: "What if everything falls apart?")
        case .overthinking: return String(localized: "I can't stop replaying what I said.")
        case .shame: return String(localized: "God could never use someone like me.")
        case .healthWorries: return String(localized: "What if this symptom is something serious?")
        case .moneyWorries: return String(localized: "We're not going to have enough this month.")
        case .relationships: return String(localized: "They're going to leave me.")
        }
    }
}
