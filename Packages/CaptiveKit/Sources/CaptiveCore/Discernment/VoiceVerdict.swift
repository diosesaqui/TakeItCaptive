import Foundation

// MARK: - Whose voice is this?

/// The sort a user makes on a thought before its answer shows: whose voice
/// it is. This is the skill the app trains (Romans 12:2, "test and approve"),
/// so every capture is one rep of discernment.
///
/// Raw values are stored (Core Data `verdict`), sent to the proxy and to
/// analytics (`thought_sorted` `verdict`), so never rename one. Display text
/// lives in the app's String Catalog (`VoiceVerdict+Display.swift`).
public enum VoiceVerdict: String, Codable, CaseIterable, Sendable, Hashable {
    /// True, life-giving, sounds like the Shepherd. Gets a verse to act on,
    /// not a rebuke.
    case god
    /// A real feeling, worry or need: not every hard thought is an attack.
    /// Gets a verse and a declaration of trust, not a rebuke.
    case mine
    /// A lie that steals, kills or destroys. Gets today's full answer:
    /// rebuke, verse, declaration.
    case notMine = "not_mine"

    /// Whether the answer speaks a rebuke to the thought. Only a thought
    /// sorted as not theirs is rebuked; their own thoughts and God's voice
    /// are never commanded to leave.
    public var rebukes: Bool { self == .notMine }
}

/// What the sort step hands to the capture service.
public struct ThoughtSort: Equatable, Sendable, Hashable {
    public let verdict: VoiceVerdict
    /// True when the user opened the three tests before choosing.
    public let testsOpened: Bool

    public init(verdict: VoiceVerdict, testsOpened: Bool) {
        self.verdict = verdict
        self.testsOpened = testsOpened
    }
}

public extension Answer {
    /// This answer as it is shown for a sorted thought: the verdict attached,
    /// and the rebuke left out unless the thought was sorted as not theirs
    /// (God's voice is never rebuked, and neither is an honest feeling).
    func sorted(as verdict: VoiceVerdict?) -> Answer {
        guard let verdict else { return self }
        return Answer(thought: thought, terrain: terrain, language: language,
                      rebuke: verdict.rebukes ? rebuke : "", declaration: declaration,
                      reference: reference, verseText: verseText, referenceDisplay: referenceDisplay,
                      translation: translation, source: source, latencyMs: latencyMs, pairID: pairID,
                      usedReviewedLines: usedReviewedLines, verdict: verdict)
    }
}
