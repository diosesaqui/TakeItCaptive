import Foundation
import CaptiveCore

/// How a storm round was asked for. Carried by `AppRouter.Cover.storm`.
struct StormLaunch: Identifiable, Equatable {
    enum Kind: Equatable {
        /// "Face it as a storm" on the Answer screen: this thought becomes
        /// the storm. A new answer is stored as a thought when the storm is
        /// broken.
        case answer(Answer)
        /// Today's storm again (Home sky, widget, notification). On a new
        /// day the flow asks for today's storm first (`StormDay`). Falls back
        /// to a library storm when there is none yet.
        case lastStorm
        /// A library storm the player picked.
        case library(StormCategory)
        /// What the player typed when asked for today's storm. Sent to write
        /// the storm, never stored.
        case named(String)
        /// The same script again, after "Speak again".
        case replay(StormScript)
    }

    let id = UUID()
    let kind: Kind
    let entry: StormEntry

    static func == (l: Self, r: Self) -> Bool { l.id == r.id }
}

/// What a finished round hands back to the screen that ran it.
struct StormRoundResult: Equatable {
    let script: StormScript
    let won: Bool
    let score: Int
    let strikes: Int
    let strikesNeeded: Int
    let secondsLeft: Int
    let isComeback: Bool
    /// The declarations actually spoken (or declared by tap), in order.
    let spokenDeclarations: [String]
    /// The longest hold, for `declaration_spoken` when it is stored.
    let longestHoldMs: Int
}
