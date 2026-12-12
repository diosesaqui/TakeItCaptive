import Foundation

/// The provider that never fails: keyword topic, then the best pair in that
/// topic by word overlap. Last in the chain and also the engine's fallback when
/// every other provider fails or runs past the deadline. Never tailors.
public struct CuratedAnswerProvider: AnswerProvider {

    public let source: AnswerSource = .curated

    public init() {}

    /// Returns nil only when the library is empty.
    public func select(for request: AnswerRequest, from library: AnswerLibrary) async throws -> AnswerSelection? {
        guard let pair = Self.pick(for: request, in: library) else { return nil }
        return AnswerSelection(topic: pair.topic, pairID: pair.id, tailoredDeclaration: nil)
    }

    /// Synchronous pick, shared with `AnswerEngine`'s fallback.
    public static func pick(for request: AnswerRequest, in library: AnswerLibrary) -> AnswerPair? {
        guard !library.pairs.isEmpty else { return nil }
        let classifier = KeywordTopicClassifier(library: library)
        let topic = classifier.classify(request.thought, preferred: request.preferredTopics)
        return bestPair(in: topic, for: request, in: library)
    }

    /// The best pair inside a topic. When the topic has no pairs, the first of
    /// the user's topics (then `Topic.allCases`) that has some is used instead.
    public static func bestPair(in topic: Topic, for request: AnswerRequest, in library: AnswerLibrary) -> AnswerPair? {
        var candidates = library.pairs(for: topic)
        if candidates.isEmpty {
            for other in request.preferredTopics + Topic.allCases {
                let pairs = library.pairs(for: other)
                if !pairs.isEmpty { candidates = pairs; break }
            }
        }
        return bestPair(among: candidates, thought: request.thought, excluding: request.excludedPairIDs)
    }

    /// Pairs shown recently are skipped unless every candidate was shown
    /// recently. Highest score wins; ties go to the smallest id, so the same
    /// thought always gets the same pair.
    public static func bestPair(among candidates: [AnswerPair], thought: String, excluding excluded: Set<String>) -> AnswerPair? {
        let fresh = candidates.filter { !excluded.contains($0.id) }
        let pool = fresh.isEmpty ? candidates : fresh
        guard !pool.isEmpty else { return nil }

        let normalized = TextMatching.normalize(thought)
        let words = TextMatching.words(ofNormalized: normalized)
        let thoughtWords = Set(words.filter { $0.count >= 3 && !stopWords.contains($0) })

        var best: AnswerPair?
        var bestScore = Int.min
        for pair in pool {
            let score = relevance(of: pair, normalized: normalized, words: words, thoughtWords: thoughtWords)
            if score > bestScore || (score == bestScore && pair.id < (best?.id ?? "")) {
                best = pair
                bestScore = score
            }
        }
        return best
    }

    /// Pair keywords count most (by length, as in the classifier); each content
    /// word the thought shares with the declaration or verse adds a little.
    static func relevance(of pair: AnswerPair, normalized: String, words: [String], thoughtWords: Set<String>) -> Int {
        let keywordScore = KeywordTopicClassifier.keywordScore(pair.keywords, normalized: normalized, words: words)
        let pairText = TextMatching.normalize(pair.declaration + " " + pair.verseText)
        let pairWords = Set(TextMatching.words(ofNormalized: pairText))
        let overlap = thoughtWords.intersection(pairWords).count
        return keywordScore * 2 + overlap
    }

    static let stopWords: Set<String> = [
        "the", "and", "but", "for", "are", "was", "were", "you", "your", "his",
        "her", "him", "she", "they", "them", "their", "this", "that", "with",
        "have", "has", "had", "not", "all", "any", "can", "cant", "will",
        "wont", "dont", "just", "what", "when", "who", "how", "why", "about",
        "from", "into", "out", "over", "our", "its", "too", "very", "been",
        "being", "get", "got", "going", "gonna", "keep", "feel", "like",
        "know", "think", "really", "never", "ever", "always", "because",
        "there", "here", "then", "than", "some", "something", "everything",
        "anything", "nothing", "would", "could", "should", "myself",
    ]
}
