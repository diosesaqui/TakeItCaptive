import Foundation

/// Shared text normalisation for the crisis screen and the keyword classifier.
///
/// Both match phrases on word boundaries, never as bare substrings, because a
/// bare `contains` makes "ill" match "still" and "kms" match the middle of a
/// word. The normalised form is lowercased, has accents folded (so Spanish
/// "preocupación" and a hurried "preocupacion" are one spelling, and "ñ" reads
/// as "n"), has apostrophes removed (so
/// "don't", "don’t" and "dont" are one spelling), turns every other
/// non-letter, non-digit character into a single space, and is padded with one
/// space at each end. A phrase then matches a whole run of words with
/// `normalized.contains(" " + phrase + " ")`.
enum TextMatching {

    /// Lowercased, accents folded, apostrophes removed, punctuation collapsed to single spaces,
    /// padded with a leading and trailing space. Empty input gives `" "`.
    static func normalize(_ input: String) -> String {
        var out = " "
        out.reserveCapacity(input.count + 2)
        var lastWasSpace = true
        let folded = input.folding(options: [.caseInsensitive, .diacriticInsensitive],
                                   locale: Locale(identifier: "en_US_POSIX"))
        for ch in folded.lowercased() {
            if ch == "'" || ch == "\u{2019}" || ch == "\u{2018}" || ch == "`" || ch == "\u{02BC}" {
                continue
            }
            if ch.isLetter || ch.isNumber {
                out.append(ch)
                lastWasSpace = false
            } else if !lastWasSpace {
                out.append(" ")
                lastWasSpace = true
            }
        }
        if !lastWasSpace { out.append(" ") }
        return out
    }

    /// A phrase in the same form as `normalize` but without the padding, so it
    /// can be wrapped in spaces for a whole-word match.
    static func normalizePhrase(_ phrase: String) -> String {
        normalize(phrase).trimmingCharacters(in: .whitespaces)
    }

    /// The words of an already-normalised string.
    static func words(ofNormalized normalized: String) -> [String] {
        normalized.split(separator: " ").map(String.init)
    }

    /// Whole-word match of an already-normalised phrase inside an
    /// already-normalised (padded) text.
    static func containsPhrase(_ normalizedText: String, _ normalizedPhrase: String) -> Bool {
        guard !normalizedPhrase.isEmpty else { return false }
        return normalizedText.contains(" " + normalizedPhrase + " ")
    }
}
