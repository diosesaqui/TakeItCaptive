import Foundation

/// The provider that never fails while the library has pairs: the terrain on
/// device, then the reviewed pair in that terrain that best answers what was
/// typed. Last in the chain, and also what the engine uses when Claude times
/// out, fails, or writes a line that breaks the house rules.
public struct LibraryAnswerProvider: AnswerProvider {

    public let source: AnswerSource = .library
    public let library: AnswerLibrary

    public init(library: AnswerLibrary) {
        self.library = library
    }

    /// Nil only when the library has no pairs at all.
    public func write(for request: AnswerRequest) async throws -> ProviderReply? {
        guard let pick = LibraryMatcher.pick(for: request, in: library) else { return nil }
        return .written(WrittenAnswer(terrain: pick.pair.terrain, rebuke: pick.lines.rebuke,
                                      declaration: pick.lines.declaration, reference: pick.pair.reference,
                                      language: pick.language, pairID: pick.pair.id))
    }
}

/// Chooses reviewed pairs for a thought. Ported from SpeakLife's
/// `ThoughtClassifier.counter(for:matching:)` and `ThoughtCounterLibrary`.
///
/// Inside a terrain the choice is relevance, never a hash: each word the
/// thought shares with a pair (its lines and keywords) is weighted by how rare
/// it is across the library, so "coming" and "back" cannot outscore one
/// distinctive word, and a pair's own keywords count double by length. Below
/// the floor the "match" is noise, and the terrain's first pair by id (its
/// curated lead) wins. Ties break on id, so the same sentence always gets the
/// same pair.
public enum LibraryMatcher {

    public struct Pick: Equatable, Sendable {
        public let pair: LibraryPair
        public let lines: PairLines
        /// The language of `lines`: the requested one, or English when the
        /// library has no lines at all in the requested language.
        public let language: AppLanguage
    }

    /// Tuned in SpeakLife against its bank: one word unique to one entry
    /// scores 1.0; two common words score about 0.5.
    static let relevanceFloor = 0.7

    /// The best pair for a request: classify, then rank in that terrain.
    /// Falls back to the user's preferred terrains, then any terrain with
    /// pairs. Nil only when the library is empty.
    public static func pick(for request: AnswerRequest, in library: AnswerLibrary) -> Pick? {
        let classifier = TerrainClassifier(library: library)
        let terrain = classifier.terrain(for: request.thought, preferred: request.preferredTerrains)
        return pick(in: terrain, for: request, in: library, allowOtherTerrains: true)
    }

    /// The best pair inside one terrain. With `allowOtherTerrains`, an empty
    /// terrain borrows from the preferred terrains, then `Terrain.allCases`.
    public static func pick(in terrain: Terrain, for request: AnswerRequest, in library: AnswerLibrary,
                            allowOtherTerrains: Bool = false) -> Pick? {
        ranked(in: terrain, for: request, in: library, allowOtherTerrains: allowOtherTerrains).first
    }

    /// Every candidate, best first. Pairs shown recently come last (used only
    /// when nothing fresh is left).
    public static func ranked(in terrain: Terrain, for request: AnswerRequest, in library: AnswerLibrary,
                              allowOtherTerrains: Bool = false) -> [Pick] {
        let language = library.hasPairs(in: request.language) ? request.language : .en
        var candidates = library.pairs(in: terrain, language: language)
        if candidates.isEmpty && allowOtherTerrains {
            for other in request.preferredTerrains + Terrain.allCases {
                let pairs = library.pairs(in: other, language: language)
                if !pairs.isEmpty { candidates = pairs; break }
            }
        }
        guard !candidates.isEmpty else { return [] }

        let normalized = TextMatching.normalize(request.thought)
        let words = TextMatching.words(ofNormalized: normalized)
        let typed = meaningfulWords(normalized)
        let frequency = wordFrequency(in: library, language: language)

        let scored: [(pair: LibraryPair, score: Double)] = candidates.map { pair in
            (pair: pair, score: relevance(of: pair, language: language, normalized: normalized,
                             words: words, typed: typed, frequency: frequency))
        }
        let ordered = scored.sorted { lhs, rhs in
            let l = lhs.score >= relevanceFloor ? lhs.score : 0
            let r = rhs.score >= relevanceFloor ? rhs.score : 0
            if l != r { return l > r }
            return lhs.pair.id < rhs.pair.id
        }
        let fresh = ordered.filter { !request.excludedPairIDs.contains($0.pair.id) }
        let stale = ordered.filter { request.excludedPairIDs.contains($0.pair.id) }
        return (fresh + stale).compactMap { item -> Pick? in
            guard let lines = item.pair.lines(language) else { return nil }
            return Pick(pair: item.pair, lines: lines, language: language)
        }
    }

    // MARK: - Scoring

    static func relevance(of pair: LibraryPair, language: AppLanguage, normalized: String, words: [String],
                          typed: Set<String>, frequency: [String: Int]) -> Double {
        let keywordScore = TerrainClassifier.keywordScore(pair.keywords[language], normalized: normalized, words: words)
        var score = Double(keywordScore) * 2.0 / 10.0
        for word in typed.intersection(pairWords(pair, language: language)) {
            score += 1.0 / Double(frequency[word] ?? 1)
        }
        return score
    }

    static func pairWords(_ pair: LibraryPair, language: AppLanguage) -> Set<String> {
        guard let lines = pair.lines(language) else { return [] }
        let text = ([lines.rebuke, lines.declaration] + pair.keywords[language]).joined(separator: " ")
        return meaningfulWords(TextMatching.normalize(text))
    }

    static func wordFrequency(in library: AnswerLibrary, language: AppLanguage) -> [String: Int] {
        var frequency: [String: Int] = [:]
        for pair in library.pairs {
            for word in pairWords(pair, language: language) {
                frequency[word, default: 0] += 1
            }
        }
        return frequency
    }

    /// Words worth scoring on: longer than two letters and not a function
    /// word in either language (or a name of God, which is in every line).
    static func meaningfulWords(_ normalized: String) -> Set<String> {
        Set(TextMatching.words(ofNormalized: normalized).filter { $0.count > 2 && !stopWords.contains($0) })
    }

    /// Normalised (no accents, no apostrophes).
    static let stopWords: Set<String> = [
        // English
        "the", "and", "but", "for", "are", "was", "were", "you", "your", "his",
        "her", "him", "she", "they", "them", "their", "this", "that", "with",
        "have", "has", "had", "not", "all", "any", "can", "cant", "will",
        "wont", "dont", "just", "what", "when", "who", "how", "why", "about",
        "from", "into", "out", "over", "our", "its", "too", "very", "been",
        "being", "get", "got", "going", "gonna", "keep", "feel", "like",
        "know", "think", "really", "never", "ever", "always", "because",
        "there", "here", "then", "than", "some", "something", "everything",
        "anything", "nothing", "would", "could", "should", "myself", "mine",
        "god", "lord", "jesus", "christ",
        // Spanish
        "que", "los", "las", "una", "uno", "unos", "unas", "del", "por", "para",
        "con", "sin", "sus", "mis", "tus", "como", "pero", "mas", "esta", "este",
        "esto", "estoy", "estas", "eso", "esa", "ese", "son", "soy", "eres",
        "fue", "ser", "hay", "muy", "todo", "toda", "todos", "todas", "nada",
        "algo", "cuando", "donde", "porque", "aqui", "ahi", "tengo", "tiene",
        "siempre", "nunca", "mucho", "poco", "tan", "ya", "solo", "sobre",
        "entre", "hasta", "desde", "contra", "ante", "bajo", "mismo", "misma",
        "dios", "senor", "cristo",
    ]
}
