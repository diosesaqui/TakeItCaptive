import Foundation

/// A language-neutral Bible reference: a USFM book code, a chapter and one
/// verse or a range of verses in that chapter. "ISA 26:3", "PHP 4:6-7".
///
/// Claude returns this form and the library stores it; the app looks the text
/// up in the bundled Bible for the user's language and shows the book's name
/// in that language. Nothing that carries Scripture text is ever generated.
///
/// Encoded as its USFM string ("PHP 4:6-7") so JSON and Core Data hold one
/// plain value.
public struct VerseReference: Hashable, Sendable, Codable, CustomStringConvertible {
    /// USFM book code, upper case: "GEN" ... "REV".
    public let book: String
    /// 1-based.
    public let chapter: Int
    /// 1-based first verse.
    public let verse: Int
    /// Last verse of a range in the same chapter, or nil for one verse.
    public let endVerse: Int?

    /// Nil unless the book code is one of the 66 and the numbers make sense.
    public init?(book: String, chapter: Int, verse: Int, endVerse: Int? = nil) {
        let code = book.uppercased()
        guard Self.bookCodes.contains(code), chapter >= 1, verse >= 1 else { return nil }
        if let endVerse, endVerse < verse { return nil }
        self.book = code
        self.chapter = chapter
        self.verse = verse
        self.endVerse = (endVerse == verse) ? nil : endVerse
    }

    /// Parses "ISA 26:3", "PHP 4:6-7", "php 4:6–7", " 1CO 13:4 ". Book names
    /// ("Isaiah 26:3") are not accepted: the contract is USFM codes, and a
    /// guess at a name is how a reference lands in the wrong book.
    public init?(_ string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count == 2 else { return nil }
        let book = String(parts[0])
        let location = parts[1]
            .replacingOccurrences(of: "\u{2013}", with: "-") // en dash
            .replacingOccurrences(of: "\u{2014}", with: "-") // em dash
        let chapterAndVerses = location.split(separator: ":", omittingEmptySubsequences: false)
        guard chapterAndVerses.count == 2, let chapter = Int(chapterAndVerses[0]) else { return nil }
        let verses = chapterAndVerses[1].split(separator: "-", omittingEmptySubsequences: false)
        guard (1...2).contains(verses.count), let first = Int(verses[0]) else { return nil }
        var last: Int?
        if verses.count == 2 {
            guard let end = Int(verses[1]) else { return nil }
            last = end
        }
        self.init(book: book, chapter: chapter, verse: first, endVerse: last)
    }

    /// Every verse number in the reference, in order.
    public var verses: ClosedRange<Int> { verse...(endVerse ?? verse) }

    /// "PHP 4:6-7" (hyphen, the USFM form).
    public var usfm: String {
        if let endVerse { return "\(book) \(chapter):\(verse)-\(endVerse)" }
        return "\(book) \(chapter):\(verse)"
    }

    /// "4:6–7" with an en dash, for display after a localized book name.
    public var chapterAndVerseDisplay: String {
        if let endVerse { return "\(chapter):\(verse)\u{2013}\(endVerse)" }
        return "\(chapter):\(verse)"
    }

    public var description: String { usfm }

    // MARK: - Codable

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let parsed = VerseReference(raw) else {
            throw DecodingError.dataCorruptedError(in: container,
                                                   debugDescription: "Not a USFM reference: \(raw)")
        }
        self = parsed
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(usfm)
    }

    // MARK: - Books

    /// The 66 USFM book codes in canonical order, the keys of the bundled
    /// Bible files.
    public static let bookCodes: [String] = [
        "GEN", "EXO", "LEV", "NUM", "DEU", "JOS", "JDG", "RUT", "1SA", "2SA",
        "1KI", "2KI", "1CH", "2CH", "EZR", "NEH", "EST", "JOB", "PSA", "PRO",
        "ECC", "SNG", "ISA", "JER", "LAM", "EZK", "DAN", "HOS", "JOL", "AMO",
        "OBA", "JON", "MIC", "NAM", "HAB", "ZEP", "HAG", "ZEC", "MAL",
        "MAT", "MRK", "LUK", "JHN", "ACT", "ROM", "1CO", "2CO", "GAL", "EPH",
        "PHP", "COL", "1TH", "2TH", "1TI", "2TI", "TIT", "PHM", "HEB", "JAS",
        "1PE", "2PE", "1JN", "2JN", "3JN", "JUD", "REV",
    ]
}

/// Looks up Scripture for a reference. The app's `BibleService` reads the
/// bundled public-domain Bibles; tests use a dictionary. Synchronous and
/// thread-safe: the engine calls it off the main thread.
public protocol VerseLookup: Sendable {
    /// The verse text (verses of a range joined with a space), or nil when the
    /// reference is not in the bundled Bible for that language.
    func verseText(for reference: VerseReference, language: AppLanguage) -> String?
    /// "Isaías 26:3", "Philippians 4:6–7".
    func displayReference(_ reference: VerseReference, language: AppLanguage) -> String
    /// The translation's short name shown with the reference: "BSB", "RV1909".
    func translationCode(for language: AppLanguage) -> String
}
