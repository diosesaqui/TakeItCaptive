import Foundation

// MARK: - Topic

/// The seven onboarding topics, kept for onboarding personalization and as
/// the answer engine's tie-breaker (`Topic.terrain`). Answers themselves are
/// filed under SpeakLife's nine terrains (`Terrain`). Raw values are stored in
/// settings and analytics, so never rename a raw value.
public enum Topic: String, Codable, CaseIterable, Sendable, Hashable {
    case anxiety
    case fearOfFuture = "fear_of_future"
    case overthinking
    case shame
    case healthWorries = "health_worries"
    case moneyWorries = "money_worries"
    case relationships

    // Display text (the chip label and the example thought) lives in the
    // app's String Catalog: see `Topic+Display.swift` in the app target.
    // CaptiveCore holds no user-facing text.
}

// MARK: - Translation

/// Bible translations offered in Settings in v1 of the spec.
/// No longer used by the answer engine: verse text now comes from the bundled
/// public-domain Bibles (BSB in English, RV1909 in Spanish). The spec replaces
/// this Settings row with Language; kept so stored settings still decode.
public enum BibleTranslation: String, Codable, CaseIterable, Sendable {
    case nkjv = "NKJV"
    case niv = "NIV"
    case esv = "ESV"
}

// MARK: - Answers

/// Which provider wrote an answer.
public enum AnswerSource: String, Codable, Sendable {
    /// Claude, through the server proxy, for this exact thought.
    case claude
    /// The reviewed library, chosen on device.
    case library
}

/// What a provider is asked.
public struct AnswerRequest: Equatable, Sendable {
    public let thought: String
    /// The language the answer is written in (the phone's language).
    public let language: AppLanguage
    /// The terrains of the topics the user picked in onboarding, used as the
    /// tie-breaker when the on-device classifier cannot place a sentence.
    public let preferredTerrains: [Terrain]
    /// Library pairs shown in the last 14 days, skipped when the terrain has
    /// others.
    public let excludedPairIDs: Set<String>
    /// Whose voice the user said the thought is, when they sorted it first.
    /// The proxy writes for the verdict (no rebuke for God's voice or their
    /// own); nil writes as before, for a lie.
    public let verdict: VoiceVerdict?

    public init(thought: String, language: AppLanguage = .en,
                preferredTerrains: [Terrain] = [], excludedPairIDs: Set<String> = [],
                verdict: VoiceVerdict? = nil) {
        self.thought = thought
        self.language = language
        self.preferredTerrains = preferredTerrains
        self.excludedPairIDs = excludedPairIDs
        self.verdict = verdict
    }
}

/// What a provider wrote, before the engine checks it. Never Scripture: only
/// a reference, which the engine looks up in the bundled Bible.
public struct WrittenAnswer: Equatable, Sendable {
    public let terrain: Terrain
    /// Name it: spoken to the thing.
    public let rebuke: String
    /// Beat it: first person, present tense.
    public let declaration: String
    /// Nil when the provider returned something that is not a USFM reference;
    /// the engine then uses the library pair's verse and declaration.
    public let reference: VerseReference?
    public let language: AppLanguage
    /// The library pair these lines came from, when they did.
    public let pairID: String?

    public init(terrain: Terrain, rebuke: String, declaration: String,
                reference: VerseReference?, language: AppLanguage, pairID: String? = nil) {
        self.terrain = terrain
        self.rebuke = rebuke
        self.declaration = declaration
        self.reference = reference
        self.language = language
        self.pairID = pairID
    }
}

/// A provider's reply.
public enum ProviderReply: Equatable, Sendable {
    case written(WrittenAnswer)
    /// The writer read the thought and will not write for it (for example a
    /// request to harm someone). Final: no fallback answer follows.
    case declined(message: String)
}

/// A checked answer, ready for the Answer screen: three parts spoken and read
/// in order. Name it (the rebuke), Answer it (the verse), Beat it (the
/// declaration).
public struct Answer: Equatable, Sendable {
    public let thought: String
    public let terrain: Terrain
    public let language: AppLanguage
    /// Name it: spoken to the thing, naming it.
    public let rebuke: String
    /// Beat it: the finished fact about who they are.
    public let declaration: String
    /// Answer it: the verse the declaration stands on.
    public let reference: VerseReference
    /// Looked up in the bundled Bible for `language`, never generated.
    public let verseText: String
    /// The reference in the user's language: "Isaías 26:3".
    public let referenceDisplay: String
    /// "BSB" or "RV1909".
    public let translation: String
    public let source: AnswerSource
    public let latencyMs: Int
    /// The library pair that supplied any part of this answer, if one did.
    public let pairID: String?
    /// True when a written line failed the house rules or its verse was not
    /// found, and a reviewed line took its place.
    public let usedReviewedLines: Bool
    /// Whose voice the user sorted the thought as, before this answer
    /// showed. Nil for a thought that was not sorted (onboarding, older
    /// builds). See `Answer.sorted(as:)`.
    public var verdict: VoiceVerdict?

    public init(thought: String, terrain: Terrain, language: AppLanguage,
                rebuke: String, declaration: String, reference: VerseReference,
                verseText: String, referenceDisplay: String, translation: String,
                source: AnswerSource, latencyMs: Int, pairID: String? = nil,
                usedReviewedLines: Bool = false, verdict: VoiceVerdict? = nil) {
        self.thought = thought
        self.terrain = terrain
        self.language = language
        self.rebuke = rebuke
        self.declaration = declaration
        self.reference = reference
        self.verseText = verseText
        self.referenceDisplay = referenceDisplay
        self.translation = translation
        self.source = source
        self.latencyMs = latencyMs
        self.pairID = pairID
        self.usedReviewedLines = usedReviewedLines
        self.verdict = verdict
    }
}

/// What the engine hands back for a thought.
public enum AnswerOutcome: Equatable, Sendable {
    case answered(Answer)
    /// Claude declined. Show the calm declined screen; nothing else is written.
    case declined(message: String)
}

// MARK: - Stored thoughts

/// A captured thought as the app stores it. Value type; the Core Data store
/// maps to and from it so nothing above the storage layer sees managed objects.
///
/// Records written by v1 (curated topics, NIV text) stay readable: they have a
/// `topic` and no `terrain`, `rebuke`, `reference` or `language`. New records
/// fill the new fields and leave `topic` nil.
public struct ThoughtRecord: Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public var text: String
    /// v1 only. Nil on records written by the new engine.
    public var topic: Topic?
    public var terrain: Terrain?
    public var language: AppLanguage?
    /// Name it. Empty on v1 records.
    public var rebuke: String
    /// USFM reference. Nil on v1 records.
    public var reference: VerseReference?
    /// The library pair that supplied the answer, or "" when Claude wrote it.
    public var pairID: String
    /// The verse text as shown when the thought was captured.
    public var verseText: String
    /// The reference as displayed when captured ("Isaías 26:3"); on v1
    /// records the English reference ("Philippians 4:6").
    public var verseReference: String
    /// "BSB", "RV1909"; "NIV" on v1 records.
    public var translation: String
    /// Beat it.
    public var declaration: String
    public var createdAt: Date
    /// Times the declaration was spoken for this thought. The Home counter is
    /// the sum of this across every record, so it never resets.
    public var timesSpoken: Int
    public var lastSpokenAt: Date?
    public var isOvercome: Bool
    public var overcomeAt: Date?
    /// The first capture, made inside onboarding. It is free and does not
    /// count against the free allowance.
    public var isOnboardingCapture: Bool
    /// Whose voice the user sorted it as. Nil on thoughts captured before
    /// the sort step, and on the onboarding capture.
    public var verdict: VoiceVerdict?
    /// Each time the user marked "It came back", oldest first. The capture
    /// itself is not a return. See `RecurrenceSummary`.
    public var returnDates: [Date]

    public init(id: UUID = UUID(), text: String, topic: Topic? = nil, terrain: Terrain? = nil,
                language: AppLanguage? = nil, rebuke: String = "", reference: VerseReference? = nil,
                pairID: String = "", verseText: String, verseReference: String, translation: String,
                declaration: String, createdAt: Date = Date(), timesSpoken: Int = 1,
                lastSpokenAt: Date? = Date(), isOvercome: Bool = false,
                overcomeAt: Date? = nil, isOnboardingCapture: Bool = false,
                verdict: VoiceVerdict? = nil, returnDates: [Date] = []) {
        self.id = id
        self.text = text
        self.topic = topic
        self.terrain = terrain
        self.language = language
        self.rebuke = rebuke
        self.reference = reference
        self.pairID = pairID
        self.verseText = verseText
        self.verseReference = verseReference
        self.translation = translation
        self.declaration = declaration
        self.createdAt = createdAt
        self.timesSpoken = timesSpoken
        self.lastSpokenAt = lastSpokenAt
        self.isOvercome = isOvercome
        self.overcomeAt = overcomeAt
        self.isOnboardingCapture = isOnboardingCapture
        self.verdict = verdict
        self.returnDates = returnDates.sorted()
    }

    public init(answer: Answer, createdAt: Date = Date(), isOnboardingCapture: Bool = false) {
        self.init(text: answer.thought, topic: nil, terrain: answer.terrain, language: answer.language,
                  rebuke: answer.rebuke, reference: answer.reference, pairID: answer.pairID ?? "",
                  verseText: answer.verseText, verseReference: answer.referenceDisplay,
                  translation: answer.translation, declaration: answer.declaration,
                  createdAt: createdAt, timesSpoken: 1, lastSpokenAt: createdAt,
                  isOnboardingCapture: isOnboardingCapture, verdict: answer.verdict)
    }

    /// How often this thought has come back, for "Came back 4 times, last 6
    /// days ago" and the week-by-week bars.
    public var recurrence: RecurrenceSummary {
        RecurrenceSummary(returnDates: returnDates)
    }

    /// The terrain for analytics: the stored one, or a v1 topic's terrain.
    public var effectiveTerrain: Terrain? {
        terrain ?? topic?.terrain
    }
}

// MARK: - Input

public enum InputMethod: String, Codable, Sendable {
    case typed
    case voice
}

/// Where a paywall was opened from (analytics `placement`).
public enum PaywallPlacement: String, Codable, Sendable {
    case onboarding
    case allowance
    case settings
    /// A free player's daily storm is used, or they asked for a Claude storm.
    case storm
}

/// Where a storm round was opened from (analytics `entry`).
public enum StormEntry: String, Codable, Sendable, Hashable {
    /// "Face it as a storm" on the Answer screen.
    case answer
    /// The sky on Home.
    case home
    case widget
    case notification
    /// "Speak again" after a lost round, or picking another library storm.
    case replay
}

/// Where the SpeakLife bridge card was tapped (analytics `placement`).
public enum BridgePlacement: String, Codable, Sendable {
    case thirdCapture = "3rd_capture"
    case tenthCapture = "10th_capture"
    case settings
}

/// Where the rating prompt was requested (analytics `placement`).
public enum ReviewPlacement: String, Codable, Sendable {
    case onboarding
    case fifthCapture = "5th_capture"
}

/// Where the App Store review page was opened from (analytics `placement`).
public enum RateAppPlacement: String, Codable, Sendable {
    case settings
}
