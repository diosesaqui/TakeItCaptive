import Foundation

/// Sorts a thought into one of the seven topics on device, with no model.
///
/// Borrowed from SpeakLife's `TerrainLexicon`: it scores every topic and takes
/// the highest instead of taking the first keyword that fires, and a key's
/// weight is its length, so a specific phrase ("test results") outranks a
/// stray short word. Single-word keys match when a word in the thought starts
/// with them ("anxiet" catches anxiety and anxious; "ill" can never match
/// "still"). Multi-word keys match whole words.
///
/// The library's own pair keywords are added to the lexicon, so new content
/// widens what the classifier recognises without a code change.
public struct KeywordTopicClassifier: Sendable {

    /// Lexicon keys per topic, already normalised (lowercase, no apostrophes).
    private let lexicon: [Topic: [String]]

    /// - Parameter library: when given, each pair's keywords join its topic.
    public init(library: AnswerLibrary? = nil) {
        var merged: [Topic: [String]] = [:]
        for topic in Topic.allCases {
            var keys = Self.baseLexicon[topic] ?? []
            if let library {
                for pair in library.pairs(for: topic) { keys.append(contentsOf: pair.keywords) }
            }
            var seen = Set<String>()
            merged[topic] = keys
                .map(TextMatching.normalizePhrase)
                .filter { !$0.isEmpty && seen.insert($0).inserted }
        }
        self.lexicon = merged
    }

    /// The best topic for the text. Ties, and text that matches nothing, go to
    /// the user's onboarding topics in their order, then `Topic.allCases`
    /// order, so the same sentence always lands in the same place.
    public func classify(_ text: String, preferred: [Topic]) -> Topic {
        let scored = scores(for: text)
        let best = scored.values.max() ?? 0
        guard best > 0 else { return preferred.first ?? .anxiety }
        let tied = Set(scored.filter { $0.value == best }.map(\.key))
        for topic in preferred + Topic.allCases where tied.contains(topic) {
            return topic
        }
        return preferred.first ?? .anxiety
    }

    /// Every topic's score (sum of matched key lengths). Zero means no match.
    public func scores(for text: String) -> [Topic: Int] {
        let normalized = TextMatching.normalize(text)
        let words = TextMatching.words(ofNormalized: normalized)
        var result: [Topic: Int] = [:]
        for topic in Topic.allCases {
            var score = 0
            for key in lexicon[topic] ?? [] where Self.matches(key, normalized: normalized, words: words) {
                score += key.count
            }
            result[topic] = score
        }
        return result
    }

    /// The score of one pair's keywords against a thought, for ranking pairs
    /// inside a topic.
    static func keywordScore(_ keywords: [String], normalized: String, words: [String]) -> Int {
        var score = 0
        for key in keywords {
            let k = TextMatching.normalizePhrase(key)
            if !k.isEmpty, matches(k, normalized: normalized, words: words) { score += k.count }
        }
        return score
    }

    static func matches(_ key: String, normalized: String, words: [String]) -> Bool {
        if key.contains(" ") {
            return TextMatching.containsPhrase(normalized, key)
        }
        return words.contains { $0.hasPrefix(key) }
    }

    // MARK: - Lexicon

    /// Written for how people type at 2am. Overlap between topics is expected;
    /// scoring resolves it. Keys are in the normalised form: lowercase, no
    /// apostrophes ("cant", not "can't").
    static let baseLexicon: [Topic: [String]] = [
        .anxiety: [
            "anxiet", "anxious", "panic", "worry", "worried", "worrying", "nervous",
            "on edge", "dread", "afraid", "scared", "fear", "terrif", "frighten",
            "freaking out", "overwhelm", "cant breathe", "heart racing",
            "something bad", "something terrible", "uneasy", "restless", "tense",
            "stress", "shaking",
        ],
        .fearOfFuture: [
            "future", "tomorrow", "what if", "falls apart", "fall apart",
            "falling apart", "never get better", "never change", "uncertain",
            "unknown", "next year", "next month", "someday", "wont work out",
            "not going to work out", "going to happen", "worst case",
            "lose everything", "losing everything", "end up", "interview",
            "decision", "what will happen", "never going to", "too late",
        ],
        .overthinking: [
            "overthink", "over think", "replay", "cant stop thinking",
            "keep thinking", "racing thoughts", "my mind", "my head", "ruminat",
            "spiral", "second guess", "analyz", "analys", "what i said",
            "what they said", "what she said", "what he said", "conversation",
            "obsess", "cant sleep", "awake at night", "cant turn off",
            "in my head", "loop", "thoughts",
        ],
        .shame: [
            "shame", "ashamed", "guilt", "guilty", "unworthy", "not worthy",
            "worthless", "dirty", "disgust", "failure", "my past", "what i did",
            "unforgiv", "condemn", "judged", "bad person", "hypocrite",
            "mistake", "messed up", "screwed up", "my sin", "sins", "sinn", "embarrass", "regret",
            "too far gone", "someone like me", "could never use", "deserve",
            "not good enough", "hate myself", "disappoint",
        ],
        .healthWorries: [
            "health", "symptom", "sick", "illness", "disease", "cancer", "tumor",
            "diagnos", "doctor", "hospital", "test results", "scan", "biopsy",
            "pain", "heart attack", "chest pain", "chest pains", "lump",
            "surgery", "blood", "chronic", "dying", "my body", "headache",
            "covid", "infection", "medicat", "medicine", "serious", "mri",
            "appointment", "die from",
        ],
        .moneyWorries: [
            "money", "bill", "rent", "mortgage", "afford", "debt", "owe",
            "paycheck", "income", "broke", "budget", "savings", "bank", "job",
            "laid off", "fired", "unemploy", "financ", "loan", "credit card",
            "have enough", "this month", "expensive", "cost", "pay", "tuition",
            "provide for", "groceries", "overdraft", "car payment",
        ],
        .relationships: [
            "marriage", "married", "husband", "wife", "spouse", "boyfriend",
            "girlfriend", "partner", "relationship", "divorce", "breakup",
            "break up", "broke up", "leave me", "leaving me", "left me",
            "cheat", "friend", "family", "my mom", "my mother", "my dad",
            "my father", "my son", "my daughter", "my kids", "my children",
            "my parents", "lonely", "alone", "rejected", "ignore", "hate me",
            "love me", "argument", "fight", "betray", "my ex", "dating", "single",
        ],
    ]
}
