import Foundation

/// Decides whether what the player said matches the declaration card.
///
/// Both strings are normalised (lowercase, accents folded, punctuation and
/// apostrophes dropped). It counts a match when 70% or more of the card's
/// words were heard. A heard word matches a card word when it is the same
/// word, or close enough to be an accent, a stumble or a recognizer slip
/// (one letter off for words of 4 letters or more, two for 8 or more). Each
/// heard word can match only one card word, so saying "I" six times does not
/// cover the card. Word order does not matter: small swaps still count.
public enum DeclarationMatcher {

    /// Spec: "count it a match at 70% or more word overlap with the card".
    public static let threshold: Double = 0.7

    public static func isMatch(spoken: String, declaration: String, threshold: Double = DeclarationMatcher.threshold) -> Bool {
        overlap(spoken: spoken, declaration: declaration) >= threshold
    }

    /// The share of the declaration's words that were heard, 0 to 1.
    public static func overlap(spoken: String, declaration: String) -> Double {
        let target = words(declaration)
        guard !target.isEmpty else { return 0 }
        var heard = words(spoken)
        guard !heard.isEmpty else { return 0 }

        var matched = 0
        for word in target {
            if let index = heard.firstIndex(of: word) {
                heard.remove(at: index)
                matched += 1
            } else if let index = heard.firstIndex(where: { isNear($0, word) }) {
                heard.remove(at: index)
                matched += 1
            }
        }
        return Double(matched) / Double(target.count)
    }

    /// Normalised words, in order.
    public static func words(_ text: String) -> [String] {
        TextMatching.words(ofNormalized: TextMatching.normalize(text))
    }

    /// A recognizer slip: one edit for words of 4 or more letters, two for 8
    /// or more. Short words must match exactly ("am" is not "an").
    static func isNear(_ a: String, _ b: String) -> Bool {
        let longer = max(a.count, b.count)
        guard longer >= 4, abs(a.count - b.count) <= 2 else { return false }
        let allowed = longer >= 8 ? 2 : 1
        return editDistance(a, b, limit: allowed) <= allowed
    }

    /// Levenshtein distance, stopping early once it passes `limit`.
    static func editDistance(_ a: String, _ b: String, limit: Int) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty { return y.count }
        if y.isEmpty { return x.count }
        var previous = Array(0...y.count)
        var current = [Int](repeating: 0, count: y.count + 1)
        for i in 1...x.count {
            current[0] = i
            var rowMin = current[0]
            for j in 1...y.count {
                let cost = x[i - 1] == y[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
                rowMin = min(rowMin, current[j])
            }
            if rowMin > limit { return rowMin }
            swap(&previous, &current)
        }
        return previous[y.count]
    }
}
