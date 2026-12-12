import Foundation
import CaptiveCore

/// The bundled public-domain Bibles, looked up by USFM reference:
/// `bible_bsb.json` (Berean Standard Bible, English) and `bible_rv1909.json`
/// (Reina-Valera 1909, Spanish). See Resources/Bible/README.md.
///
/// File format: `{"translation","name","books":{"GEN":[[v1, v2, ...], ...]}}`,
/// chapters and verses indexed from 0.
///
/// Each file (about 4 MB) is read the first time its language is needed and
/// kept for the life of the process. `preload(_:)` warms it in the background
/// at launch so the first answer does not pay for the parse. Thread-safe: the
/// answer engine calls it off the main thread.
final class BibleService: VerseLookup, @unchecked Sendable {
    // @unchecked Sendable: `loaded` is only touched under `lock`.

    static let shared = BibleService()

    private let bundle: Bundle
    private let lock = NSLock()
    private var loaded: [AppLanguage: Bible] = [:]
    /// Languages whose file could not be read, so a broken bundle is not
    /// re-parsed on every answer.
    private var failed: Set<AppLanguage> = []

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    struct Bible: Decodable {
        let translation: String
        let name: String
        let books: [String: [[String]]]
    }

    static func fileName(for language: AppLanguage) -> String {
        switch language {
        case .en: return "bible_bsb"
        case .es: return "bible_rv1909"
        }
    }

    // MARK: - VerseLookup

    func verseText(for reference: VerseReference, language: AppLanguage) -> String? {
        guard let bible = bible(for: language),
              let chapters = bible.books[reference.book],
              reference.chapter - 1 < chapters.count else { return nil }
        let verses = chapters[reference.chapter - 1]
        var parts: [String] = []
        for number in reference.verses {
            guard number - 1 < verses.count else { return nil }
            let text = verses[number - 1].trimmingCharacters(in: .whitespacesAndNewlines)
            // A few verses are empty in the source (later additions the
            // translation leaves out); a reference to one is "not found".
            guard !text.isEmpty else { return nil }
            parts.append(text)
        }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    func displayReference(_ reference: VerseReference, language: AppLanguage) -> String {
        "\(Self.bookName(reference.book, language: language)) \(reference.chapterAndVerseDisplay)"
    }

    func translationCode(for language: AppLanguage) -> String {
        switch language {
        case .en: return "BSB"
        case .es: return "RV1909"
        }
    }

    // MARK: - Loading

    /// Reads the file for a language now, off the caller's thread.
    func preload(_ language: AppLanguage) {
        Task.detached(priority: .utility) { [self] in
            _ = self.bible(for: language)
        }
    }

    private func bible(for language: AppLanguage) -> Bible? {
        lock.lock()
        defer { lock.unlock() }
        if let cached = loaded[language] { return cached }
        if failed.contains(language) { return nil }
        let name = Self.fileName(for: language)
        guard let url = bundle.url(forResource: name, withExtension: "json")
                ?? bundle.url(forResource: name, withExtension: "json", subdirectory: "Bible"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              let bible = try? JSONDecoder().decode(Bible.self, from: data) else {
            failed.insert(language)
            return nil
        }
        loaded[language] = bible
        return bible
    }

    // MARK: - Book names

    /// The book's name in the user's language ("Isaías", "Philippians").
    /// Bible book names are proper nouns fixed by each Bible's tradition, so
    /// they live here rather than in the String Catalog.
    static func bookName(_ code: String, language: AppLanguage) -> String {
        let names = language == .es ? spanishBookNames : englishBookNames
        return names[code] ?? code
    }

    static let englishBookNames: [String: String] = [
        "GEN": "Genesis", "EXO": "Exodus", "LEV": "Leviticus", "NUM": "Numbers", "DEU": "Deuteronomy",
        "JOS": "Joshua", "JDG": "Judges", "RUT": "Ruth", "1SA": "1 Samuel", "2SA": "2 Samuel",
        "1KI": "1 Kings", "2KI": "2 Kings", "1CH": "1 Chronicles", "2CH": "2 Chronicles", "EZR": "Ezra",
        "NEH": "Nehemiah", "EST": "Esther", "JOB": "Job", "PSA": "Psalm", "PRO": "Proverbs",
        "ECC": "Ecclesiastes", "SNG": "Song of Songs", "ISA": "Isaiah", "JER": "Jeremiah",
        "LAM": "Lamentations", "EZK": "Ezekiel", "DAN": "Daniel", "HOS": "Hosea", "JOL": "Joel",
        "AMO": "Amos", "OBA": "Obadiah", "JON": "Jonah", "MIC": "Micah", "NAM": "Nahum",
        "HAB": "Habakkuk", "ZEP": "Zephaniah", "HAG": "Haggai", "ZEC": "Zechariah", "MAL": "Malachi",
        "MAT": "Matthew", "MRK": "Mark", "LUK": "Luke", "JHN": "John", "ACT": "Acts",
        "ROM": "Romans", "1CO": "1 Corinthians", "2CO": "2 Corinthians", "GAL": "Galatians",
        "EPH": "Ephesians", "PHP": "Philippians", "COL": "Colossians", "1TH": "1 Thessalonians",
        "2TH": "2 Thessalonians", "1TI": "1 Timothy", "2TI": "2 Timothy", "TIT": "Titus",
        "PHM": "Philemon", "HEB": "Hebrews", "JAS": "James", "1PE": "1 Peter", "2PE": "2 Peter",
        "1JN": "1 John", "2JN": "2 John", "3JN": "3 John", "JUD": "Jude", "REV": "Revelation",
    ]

    /// TODO(content-es): native review (for example "Salmos" vs "Salmo").
    static let spanishBookNames: [String: String] = [
        "GEN": "Génesis", "EXO": "Éxodo", "LEV": "Levítico", "NUM": "Números", "DEU": "Deuteronomio",
        "JOS": "Josué", "JDG": "Jueces", "RUT": "Rut", "1SA": "1 Samuel", "2SA": "2 Samuel",
        "1KI": "1 Reyes", "2KI": "2 Reyes", "1CH": "1 Crónicas", "2CH": "2 Crónicas", "EZR": "Esdras",
        "NEH": "Nehemías", "EST": "Ester", "JOB": "Job", "PSA": "Salmos", "PRO": "Proverbios",
        "ECC": "Eclesiastés", "SNG": "Cantares", "ISA": "Isaías", "JER": "Jeremías",
        "LAM": "Lamentaciones", "EZK": "Ezequiel", "DAN": "Daniel", "HOS": "Oseas", "JOL": "Joel",
        "AMO": "Amós", "OBA": "Abdías", "JON": "Jonás", "MIC": "Miqueas", "NAM": "Nahúm",
        "HAB": "Habacuc", "ZEP": "Sofonías", "HAG": "Hageo", "ZEC": "Zacarías", "MAL": "Malaquías",
        "MAT": "Mateo", "MRK": "Marcos", "LUK": "Lucas", "JHN": "Juan", "ACT": "Hechos",
        "ROM": "Romanos", "1CO": "1 Corintios", "2CO": "2 Corintios", "GAL": "Gálatas",
        "EPH": "Efesios", "PHP": "Filipenses", "COL": "Colosenses", "1TH": "1 Tesalonicenses",
        "2TH": "2 Tesalonicenses", "1TI": "1 Timoteo", "2TI": "2 Timoteo", "TIT": "Tito",
        "PHM": "Filemón", "HEB": "Hebreos", "JAS": "Santiago", "1PE": "1 Pedro", "2PE": "2 Pedro",
        "1JN": "1 Juan", "2JN": "2 Juan", "3JN": "3 Juan", "JUD": "Judas", "REV": "Apocalipsis",
    ]
}
