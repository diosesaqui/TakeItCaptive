import Foundation

/// The machine-checkable house rules for a storm (spec, "House rules"),
/// checked in the app on everything Claude writes. A pair that fails is
/// dropped; fewer than 4 valid pairs means the round uses the library.
///
/// Declarations: first person, present tense, 10 to 18 words, authority not
/// begging, no dashes. Unlike Take It Captive's answer declaration, a storm
/// declaration may speak to the storm by name ("Fear, you have no place in my
/// house, because my God is with me"), so the low-thing word list is not used.
/// Lies: short, in the storm's voice.
public enum StormHouseRules {

    public static let declarationWordRange = 10...18
    public static let lieWordRange = 2...14
    public static let maxLieCharacters = 90

    public static func followsDeclarationRules(_ declaration: String, language: AppLanguage) -> Bool {
        let trimmed = declaration.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !HouseRules.hasDash(trimmed) else { return false }
        let raw = HouseRules.rawWords(trimmed)
        let words = raw.map(HouseRules.fold)
        guard declarationWordRange.contains(words.count) else { return false }
        let wordSet = Set(words)
        let padded = " " + words.joined(separator: " ") + " "
        func has(_ phrase: String) -> Bool { padded.contains(" " + phrase + " ") }

        switch language {
        case .en:
            guard !wordSet.isDisjoint(with: HouseRules.englishFirstPerson) else { return false }
            guard !HouseRules.englishFuture.contains(where: has) else { return false }
            guard wordSet.isDisjoint(with: HouseRules.englishHedges) else { return false }
            guard !HouseRules.englishPetitions.contains(where: has) else { return false }
            if has("i hope"), !has("i hope for") { return false }
        case .es:
            guard !wordSet.isDisjoint(with: HouseRules.spanishFirstPerson) else { return false }
            guard !HouseRules.spanishFuture.contains(where: has) else { return false }
            guard !raw.contains(where: { $0.count > 3 && $0.hasSuffix("ré") }) else { return false }
            guard wordSet.isDisjoint(with: HouseRules.spanishHedges) else { return false }
            guard !HouseRules.spanishHedgePhrases.contains(where: has) else { return false }
            guard !HouseRules.spanishPetitions.contains(where: has) else { return false }
        }
        return true
    }

    public static func followsLieRules(_ lie: String) -> Bool {
        let trimmed = lie.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= maxLieCharacters else { return false }
        return lieWordRange.contains(HouseRules.rawWords(trimmed).count)
    }

    /// The pairs that pass, in order, with a verse the bundled Bible has, no
    /// repeated declaration, at most 6.
    public static func validPairs(_ pairs: [StormPair], language: AppLanguage, verses: VerseLookup) -> [StormPair] {
        var seen = Set<String>()
        var valid: [StormPair] = []
        for pair in pairs {
            guard followsLieRules(pair.lie),
                  followsDeclarationRules(pair.declaration, language: language),
                  verses.verseText(for: pair.reference, language: language) != nil else { continue }
            let key = DeclarationMatcher.words(pair.declaration).joined(separator: " ")
            guard seen.insert(key).inserted else { continue }
            valid.append(pair)
            if valid.count == StormRules.pairRange.upperBound { break }
        }
        return valid
    }
}
