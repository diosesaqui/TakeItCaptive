import Foundation

// MARK: - Topic

/// The seven onboarding topics. Every verse-and-declaration pair in the
/// library belongs to exactly one of them. Raw values are the keys used in the
/// library JSON and in analytics, so never rename a raw value.
public enum Topic: String, Codable, CaseIterable, Sendable, Hashable {
    case anxiety
    case fearOfFuture = "fear_of_future"
    case overthinking
    case shame
    case healthWorries = "health_worries"
    case moneyWorries = "money_worries"
    case relationships

    /// The chip label shown in onboarding and Settings.
    public var displayName: String {
        switch self {
        case .anxiety: return "Anxiety"
        case .fearOfFuture: return "Fear of the future"
        case .overthinking: return "Overthinking"
        case .shame: return "Shame"
        case .healthWorries: return "Health worries"
        case .moneyWorries: return "Money worries"
        case .relationships: return "Relationships"
        }
    }

    /// The example thought pre-filled on onboarding's "Name it" screen.
    public var exampleThought: String {
        switch self {
        case .anxiety: return "I'm afraid something bad is going to happen."
        case .fearOfFuture: return "What if everything falls apart?"
        case .overthinking: return "I can't stop replaying what I said."
        case .shame: return "God could never use someone like me."
        case .healthWorries: return "What if this symptom is something serious?"
        case .moneyWorries: return "We're not going to have enough this month."
        case .relationships: return "They're going to leave me."
        }
    }
}

// MARK: - Translation

/// Bible translations offered in Settings.
/// TODO(licensing): confirm which of these may ship in a paid app before
/// launch. The bundled library currently carries one text per pair (see
/// `AnswerPair.translation`); per-translation texts come after licensing.
public enum BibleTranslation: String, Codable, CaseIterable, Sendable {
    case nkjv = "NKJV"
    case niv = "NIV"
    case esv = "ESV"
}

// MARK: - Library content

/// One curated verse-and-declaration pair. Scripture text is never generated
/// or edited by a model: providers may only choose a pair by id and tailor one
/// phrase of the declaration.
public struct AnswerPair: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let topic: Topic
    public let verseText: String
    public let verseReference: String
    public let translation: String
    public let declaration: String
    /// Words and short phrases that suggest this pair fits a thought. Used by
    /// the on-device keyword classifier and the relevance score.
    public let keywords: [String]

    public init(id: String, topic: Topic, verseText: String, verseReference: String,
                translation: String, declaration: String, keywords: [String] = []) {
        self.id = id
        self.topic = topic
        self.verseText = verseText
        self.verseReference = verseReference
        self.translation = translation
        self.declaration = declaration
        self.keywords = keywords
    }
}

/// The versioned library file bundled with the app (`answer_library_v1.json`).
public struct AnswerLibraryFile: Codable, Sendable {
    public let version: Int
    public let pairs: [AnswerPair]
    public init(version: Int, pairs: [AnswerPair]) {
        self.version = version
        self.pairs = pairs
    }
}

// MARK: - Answers

/// Which provider produced an answer.
public enum AnswerSource: String, Codable, Sendable {
    case foundationModels = "foundation_models"
    case claude
    case curated
}

/// What a provider returns: a choice, never Scripture. The engine resolves it
/// against the library and rejects any id it does not know.
public struct AnswerSelection: Equatable, Sendable {
    public let topic: Topic
    public let pairID: String
    /// The declaration with at most one phrase tailored to the user's words,
    /// or nil to use the library declaration unchanged.
    public let tailoredDeclaration: String?

    public init(topic: Topic, pairID: String, tailoredDeclaration: String? = nil) {
        self.topic = topic
        self.pairID = pairID
        self.tailoredDeclaration = tailoredDeclaration
    }
}

/// What a provider is asked.
public struct AnswerRequest: Equatable, Sendable {
    public let thought: String
    /// Topics the user picked in onboarding, used as a tie-breaker.
    public let preferredTopics: [Topic]
    /// Pairs shown in the last 14 days, skipped when the topic has others.
    public let excludedPairIDs: Set<String>

    public init(thought: String, preferredTopics: [Topic] = [], excludedPairIDs: Set<String> = []) {
        self.thought = thought
        self.preferredTopics = preferredTopics
        self.excludedPairIDs = excludedPairIDs
    }
}

/// A resolved answer ready for the Answer screen.
public struct Answer: Equatable, Sendable {
    public let thought: String
    public let pair: AnswerPair
    /// The declaration to show and speak (tailored or the library text).
    public let declaration: String
    public let isTailored: Bool
    public let source: AnswerSource
    public let latencyMs: Int

    public init(thought: String, pair: AnswerPair, declaration: String,
                isTailored: Bool, source: AnswerSource, latencyMs: Int) {
        self.thought = thought
        self.pair = pair
        self.declaration = declaration
        self.isTailored = isTailored
        self.source = source
        self.latencyMs = latencyMs
    }
}

// MARK: - Stored thoughts

/// A captured thought as the app stores it. Value type; the Core Data store
/// maps to and from it so nothing above the storage layer sees managed objects.
public struct ThoughtRecord: Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public var text: String
    public var topic: Topic
    public var pairID: String
    public var verseText: String
    public var verseReference: String
    public var translation: String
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

    public init(id: UUID = UUID(), text: String, topic: Topic, pairID: String,
                verseText: String, verseReference: String, translation: String,
                declaration: String, createdAt: Date = Date(), timesSpoken: Int = 1,
                lastSpokenAt: Date? = Date(), isOvercome: Bool = false,
                overcomeAt: Date? = nil, isOnboardingCapture: Bool = false) {
        self.id = id
        self.text = text
        self.topic = topic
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
    }

    public init(answer: Answer, createdAt: Date = Date(), isOnboardingCapture: Bool = false) {
        self.init(text: answer.thought, topic: answer.pair.topic, pairID: answer.pair.id,
                  verseText: answer.pair.verseText, verseReference: answer.pair.verseReference,
                  translation: answer.pair.translation, declaration: answer.declaration,
                  createdAt: createdAt, timesSpoken: 1, lastSpokenAt: createdAt,
                  isOnboardingCapture: isOnboardingCapture)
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
