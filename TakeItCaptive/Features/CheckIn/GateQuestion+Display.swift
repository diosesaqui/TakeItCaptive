import Foundation
import CaptiveCore

/// The words of each check-in question. Keep the Spanish in step in
/// Localizable.xcstrings.
extension GateQuestion {

    /// The question itself, asked on Home.
    var prompt: String {
        switch self {
        case .body: return String(localized: "Is your body talking to you?", comment: "Morning check-in question")
        case .money: return String(localized: "Is your bank account talking to you?", comment: "Morning check-in question")
        case .word: return String(localized: "Are thoughts coming that don't line up with God's word?", comment: "Morning check-in question")
        case .people: return String(localized: "Is a person or a conversation talking to you?", comment: "Morning check-in question")
        case .tomorrow: return String(localized: "Is tomorrow talking to you?", comment: "Morning check-in question")
        case .cameBack: return String(localized: "Did any of these come back today?", comment: "Evening check-in question")
        case .anythingElse: return String(localized: "Did anything else try to get in today?", comment: "Evening check-in question")
        }
    }

    /// One line under the question: what it covers.
    var hint: String {
        switch self {
        case .body: return String(localized: "Pain, tiredness, a symptom, a craving.")
        case .money: return String(localized: "Bills, debt, a number that keeps you up.")
        case .word: return String(localized: "Fear, shame, condemnation, \"you're not enough.\"")
        case .people: return String(localized: "Something someone said, a fight, a silence.")
        case .tomorrow: return String(localized: "What's coming, what could go wrong.")
        case .cameBack: return String(localized: "Tap any that came back, then Next.")
        case .anythingElse: return String(localized: "A thought that slipped past this morning.")
        }
    }

    /// Placeholder in the field after a yes: an example of the words as they
    /// sound in someone's head, so what they write is a full thought.
    var example: String {
        switch self {
        case .body: return String(localized: "e.g. This pain means something is really wrong.")
        case .money: return String(localized: "e.g. There won't be enough this month.")
        case .word: return String(localized: "e.g. God is tired of me.")
        case .people: return String(localized: "e.g. They don't really care about me.")
        case .tomorrow: return String(localized: "e.g. Tomorrow is going to fall apart.")
        case .cameBack, .anythingElse: return String(localized: "e.g. I'll never change.")
        }
    }
}
