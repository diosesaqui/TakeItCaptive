import Foundation
import CaptiveCore

/// A verse the app shows outside an answer (onboarding, How Jesus answered,
/// the crisis screen), read from the bundled public-domain Bible in the
/// app's language: the Berean Standard Bible in English, the Reina-Valera
/// 1909 in Spanish. The reference is shown with the book's name in that
/// language ("Romanos 12:2"). No verse text is ever typed into the code.
struct BundledVerse: Equatable {
    let reference: VerseReference
    /// The verse as the bundled Bible has it. Empty only if the bundled file
    /// cannot be read.
    let text: String
    /// "Romans 12:2", "Romanos 12:2".
    let referenceDisplay: String
    /// "BSB", "RV1909".
    let translation: String

    init(_ reference: VerseReference,
         language: AppLanguage = .current(),
         bible: BibleService = .shared) {
        self.reference = reference
        self.text = bible.verseText(for: reference, language: language) ?? ""
        self.referenceDisplay = bible.displayReference(reference, language: language)
        self.translation = bible.translationCode(for: language)
    }

    /// "Romanos 12:2 · RV1909".
    var citation: String {
        "\(referenceDisplay) \u{00B7} \(translation)"
    }
}

/// The references of every verse shown outside an answer, as USFM codes so
/// the text always comes from the bundled Bible for the user's language.
enum ScriptureRef {
    static let romans12v2 = VerseReference(book: "ROM", chapter: 12, verse: 2)!
    static let matthew4v4 = VerseReference(book: "MAT", chapter: 4, verse: 4)!
    static let matthew4v7 = VerseReference(book: "MAT", chapter: 4, verse: 7)!
    static let matthew4v10 = VerseReference(book: "MAT", chapter: 4, verse: 10)!
    static let mark4v39 = VerseReference(book: "MRK", chapter: 4, verse: 39)!
    static let corinthians2v10v5 = VerseReference(book: "2CO", chapter: 10, verse: 5)!
    static let joshua21v45 = VerseReference(book: "JOS", chapter: 21, verse: 45)!
    static let isaiah26v3 = VerseReference(book: "ISA", chapter: 26, verse: 3)!
    static let psalm34v18 = VerseReference(book: "PSA", chapter: 34, verse: 18)!
    // The three tests on "Whose voice is this?"
    static let philippians4v8 = VerseReference(book: "PHP", chapter: 4, verse: 8)!
    static let john10v10 = VerseReference(book: "JHN", chapter: 10, verse: 10)!
    static let john10v27 = VerseReference(book: "JHN", chapter: 10, verse: 27)!
    // The check-ins: guard the gate (morning), review it (evening).
    static let proverbs4v23 = VerseReference(book: "PRO", chapter: 4, verse: 23)!
    static let psalm139v23 = VerseReference(book: "PSA", chapter: 139, verse: 23)!

    /// "Matthew 4:1-11" as a passage heading in the user's language, with an
    /// en dash: "Mateo 4:1–11".
    static func passageDisplay(book: String, chapter: Int, from: Int, to: Int,
                               language: AppLanguage = .current()) -> String {
        "\(BibleService.bookName(book, language: language)) \(chapter):\(from)\u{2013}\(to)"
    }
}
