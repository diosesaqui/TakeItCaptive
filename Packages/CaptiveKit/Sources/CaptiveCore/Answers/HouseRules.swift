import Foundation

/// The house rules SpeakLife enforces on a generated answer
/// (`ThoughtClassifier.followsHouseRules` / `followsRebukeRules` in
/// SpeakLifeServices), ported per language.
///
/// Only the rules a machine can check. Whether a line is moving is not
/// testable; whether it is first person, present, short, dash-free, and
/// whether it names the thing it is supposed to displace, is. A line that
/// fails loses to the reviewed line for its terrain.
///
/// Word counts follow the spec exactly (declaration 10 to 18 words, rebuke 4
/// to 12). SpeakLife allowed slack (5 to 26 and 2 to 14); if too many good
/// lines are replaced, widen the ranges here.
///
/// TODO(content-es): the Spanish word lists below need native review.
public enum HouseRules {

    public static let declarationWordRange = 10...18
    public static let rebukeWordRange = 4...12
    /// "One sentence" in the spec; SpeakLife allows two so "I am X. I have Y."
    /// is not lost over a full stop.
    public static let maxDeclarationSentences = 2

    // MARK: - Declaration (Beat it)

    /// - Parameters:
    ///   - rebuke: the rebuke spoken before it. When given, the declaration
    ///     may not repeat the thing the rebuke named ("Cancer, you have no
    ///     claim..." then a declaration about cancer).
    public static func followsHouseRules(_ declaration: String, rebuke: String? = nil,
                                         language: AppLanguage) -> Bool {
        let trimmed = declaration.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !hasDash(trimmed) else { return false }

        let raw = rawWords(trimmed)          // lowercased, accents kept
        let words = raw.map(fold)            // accents folded
        let wordSet = Set(words)
        guard declarationWordRange.contains(words.count) else { return false }

        let sentences = trimmed.split(whereSeparator: { ".!?".contains($0) })
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard sentences.count <= maxDeclarationSentences else { return false }

        let padded = " " + words.joined(separator: " ") + " "
        func has(_ phrase: String) -> Bool { padded.contains(" " + phrase + " ") }

        switch language {
        case .en:
            // First person.
            guard !wordSet.isDisjoint(with: englishFirstPerson) else { return false }
            // Present tense, spoken as done: never "I will" or "I'm going to".
            guard !englishFuture.contains(where: has) else { return false }
            // No hedging. "hope" alone is fine (Hebrews 11:1); "I hope" hedges
            // unless it is "I hope for".
            guard wordSet.isDisjoint(with: englishHedges) else { return false }
            if has("i hope"), !has("i hope for") { return false }
            guard !has("i just") else { return false }
            // Never name the low thing, even to overrule it.
            guard wordSet.isDisjoint(with: englishLowThings) else { return false }
            guard !englishLowPhrases.contains(where: has) else { return false }
        case .es:
            guard !wordSet.isDisjoint(with: spanishFirstPerson) else { return false }
            // Future tense: "voy a ...", or a first-person future ("seré",
            // "venceré"), read with its accent so "padre" and "siempre" pass.
            guard !spanishFuture.contains(where: has) else { return false }
            guard !raw.contains(where: { $0.count > 3 && $0.hasSuffix("ré") }) else { return false }
            guard wordSet.isDisjoint(with: spanishHedges) else { return false }
            guard !spanishHedgePhrases.contains(where: has) else { return false }
            guard wordSet.isDisjoint(with: spanishLowThings) else { return false }
            guard !spanishLowPhrases.contains(where: has) else { return false }
        }

        // Never repeat what the rebuke named.
        if let rebuke {
            let named = namedThing(in: rebuke)
            if !named.isEmpty, !wordSet.isDisjoint(with: named) { return false }
        }
        return true
    }

    // MARK: - Rebuke (Name it)

    /// The rebuke's own review, and deliberately not `followsHouseRules`: it
    /// exists to name the low thing. It is checked for the things that would
    /// make it the wrong kind of sentence: asking instead of commanding, and
    /// being aimed at a person instead of the thing.
    public static func followsRebukeRules(_ rebuke: String, language: AppLanguage) -> Bool {
        let trimmed = rebuke.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !hasDash(trimmed) else { return false }

        let words = rawWords(trimmed).map(fold)
        guard rebukeWordRange.contains(words.count) else { return false }
        let padded = " " + words.joined(separator: " ") + " "
        func has(_ phrase: String) -> Bool { padded.contains(" " + phrase + " ") }

        let petitions = language == .es ? spanishPetitions : englishPetitions
        guard !petitions.contains(where: has) else { return false }

        // Never a person: no scripture gives anyone authority over another
        // free will. "Addiction, you have no claim on my son" is right;
        // "Son, you ..." is not. Both people lists are checked, so a Spanish
        // word in an English line is still caught.
        let people = englishPeople.union(spanishPeople)
        let vocative = namedThing(in: trimmed)
        guard vocative.isDisjoint(with: people) else { return false }
        for person in people where has("\(person) you") || has("\(person) tu") {
            return false
        }
        return true
    }

    // MARK: - Helpers

    /// Em dash, en dash, or a hyphen standing alone as a dash (" - ").
    static func hasDash(_ text: String) -> Bool {
        text.contains("\u{2014}") || text.contains("\u{2013}") || text.contains(" - ") || text.contains("--")
    }

    /// Lowercased words, accents kept, apostrophes (straight or curly) kept
    /// inside a word, so "I'll" stays "i'll" and is never read as "ill".
    static func rawWords(_ text: String) -> [String] {
        text.lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .split(whereSeparator: { !$0.isLetter && $0 != "'" })
            .map { String($0).trimmingCharacters(in: CharacterSet(charactersIn: "'")) }
            .filter { !$0.isEmpty }
    }

    static func fold(_ word: String) -> String {
        word.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    /// The words before the rebuke's first comma, when that part is short
    /// enough to be a name ("Fear", "the debt", "Miedo"): the thing being
    /// addressed. Function words are dropped. Empty when there is no such part.
    static func namedThing(in rebuke: String) -> Set<String> {
        guard let comma = rebuke.firstIndex(of: ",") else { return [] }
        let head = rawWords(String(rebuke[..<comma])).map(fold)
        guard !head.isEmpty, head.count <= 4 else { return [] }
        let skip: Set<String> = ["the", "this", "that", "you", "my", "spirit", "of",
                                 "el", "la", "los", "las", "este", "esta", "ese", "esa",
                                 "tu", "mi", "espiritu", "de", "del"]
        return Set(head.filter { $0.count > 2 && !skip.contains($0) })
    }

    // MARK: - English lists (SpeakLife's, plus the future-tense check)

    static let englishFirstPerson: Set<String> = ["i", "i'm", "i've", "i'll", "i'd", "my", "me", "mine", "myself"]
    static let englishFuture = ["i will", "i'll", "i shall", "i'm going to", "i am going to", "i'm gonna"]
    static let englishHedges: Set<String> = ["maybe", "hoping", "try", "trying", "might", "someday", "wish"]
    static let englishLowThings: Set<String> = [
        "afraid", "fear", "fears", "fearful", "anxious", "anxiety", "worry",
        "worried", "panic", "scared", "sick", "sickness", "illness", "ill",
        "disease", "cancer", "covid", "virus", "infection", "pain", "dying",
        "shame", "ashamed", "guilt", "guilty", "condemned", "unworthy",
        "worthless", "failure", "broke", "poverty", "debt", "lack",
        "lonely", "abandoned", "rejected", "lust", "porn",
        "addiction", "depressed", "depression", "hopeless",
    ]
    /// "alone" has two senses ("God alone"), so only the lonely phrases count.
    static let englishLowPhrases = ["feel alone", "feeling alone", "so alone", "all alone",
                                    "left alone", "am alone", "never alone", "not alone"]
    static let englishPetitions = ["please", "i pray", "i ask", "help me", "would you"]
    static let englishPeople: Set<String> = [
        "husband", "wife", "son", "daughter", "mother", "father", "mom", "dad",
        "child", "kids", "children", "boss", "friend", "brother", "sister",
        "boyfriend", "girlfriend",
    ]

    // MARK: - Spanish lists (new; folded: no accents)

    /// Spanish often drops "yo", so common first-person present verbs count
    /// as first person too ("Soy hijo amado", "Camino en paz").
    static let spanishFirstPerson: Set<String> = [
        "yo", "mi", "mis", "me", "mio", "mia", "mios", "mias", "conmigo",
        "soy", "estoy", "tengo", "vivo", "camino", "recibo", "declaro",
        "descanso", "confio", "permanezco", "puedo", "hablo", "creo",
        "pertenezco", "habito", "llevo", "sigo", "ando", "duermo", "respiro",
        "doy", "levanto", "piso", "guardo", "venzo", "reino",
    ]
    static let spanishFuture = ["voy a", "vas a", "va a", "ire a"]
    static let spanishHedges: Set<String> = ["quizas", "quiza", "ojala", "intento", "intentando",
                                             "tratando", "podria"]
    static let spanishHedgePhrases = ["tal vez", "a lo mejor", "espero que", "trato de", "algun dia"]
    static let spanishLowThings: Set<String> = [
        "miedo", "miedos", "temor", "temores", "ansiedad", "ansioso", "ansiosa",
        "preocupacion", "preocupado", "preocupada", "panico", "asustado", "asustada",
        "enfermo", "enferma", "enfermedad", "cancer", "covid", "virus", "infeccion",
        "dolor", "muriendo", "verguenza", "avergonzado", "avergonzada", "culpa",
        "culpable", "condenado", "condenada", "indigno", "indigna", "fracaso",
        "fracasado", "fracasada", "pobreza", "deuda", "deudas", "escasez",
        "carencia", "soledad", "abandonado", "abandonada", "rechazado", "rechazada",
        "rechazo", "lujuria", "pornografia", "porno", "adiccion", "deprimido",
        "deprimida", "depresion", "desesperanza",
    ]
    /// "solo" is also "only", so only the lonely phrases count.
    static let spanishLowPhrases = ["me siento solo", "me siento sola", "estoy solo", "estoy sola",
                                    "nunca solo", "nunca sola", "no estoy solo", "no estoy sola",
                                    "sin esperanza"]
    static let spanishPetitions = ["por favor", "te pido", "le pido", "te ruego", "ayudame",
                                   "podrias", "oro para", "oro por"]
    static let spanishPeople: Set<String> = [
        "esposo", "esposa", "marido", "hijo", "hija", "madre", "padre", "mama", "papa",
        "nino", "nina", "hijos", "jefe", "jefa", "amigo", "amiga", "hermano", "hermana",
        "novio", "novia",
    ]
}
