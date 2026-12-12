import Foundation

/// The reviewed fallback storms: about 25 pairs for each of the 9 storms, in
/// English and Spanish, from `storm_library.json` in the app bundle. Used for
/// the free daily storm, when Claude takes longer than 8 seconds, when the
/// phone is offline, and when Claude declines.
///
/// File shape:
/// {
///   "version": 1,
///   "storms": [
///     { "category": "fear",
///       "name": { "en": "Fear", "es": "Miedo" },
///       "pairs": [
///         { "id": "fear-01", "reference": "ISA 41:10",
///           "en": { "lie": "...", "declaration": "..." },
///           "es": { "lie": "...", "declaration": "..." } } ] } ]
/// }
public struct StormLibrary: Sendable {

    public struct Lines: Codable, Equatable, Sendable {
        public let lie: String
        public let declaration: String
        public init(lie: String, declaration: String) {
            self.lie = lie
            self.declaration = declaration
        }
    }

    public struct Entry: Codable, Equatable, Sendable {
        public let id: String
        public let reference: VerseReference
        public let en: Lines
        public let es: Lines

        public init(id: String, reference: VerseReference, en: Lines, es: Lines) {
            self.id = id
            self.reference = reference
            self.en = en
            self.es = es
        }

        public func pair(_ language: AppLanguage) -> StormPair {
            let lines = language == .es ? es : en
            return StormPair(id: id, lie: lines.lie, reference: reference, declaration: lines.declaration)
        }
    }

    public struct Storm: Codable, Equatable, Sendable {
        public let category: StormCategory
        public let name: [String: String]
        public let pairs: [Entry]

        public init(category: StormCategory, name: [String: String], pairs: [Entry]) {
            self.category = category
            self.name = name
            self.pairs = pairs
        }
    }

    struct File: Codable {
        let version: Int
        let storms: [Storm]
    }

    public static let fileName = "storm_library"

    public let storms: [Storm]

    public init(storms: [Storm]) {
        self.storms = storms
    }

    public init(data: Data) throws {
        self.storms = try JSONDecoder().decode(File.self, from: data).storms
    }

    public static func bundled(in bundle: Bundle = .main) throws -> StormLibrary {
        guard let url = bundle.url(forResource: fileName, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try StormLibrary(data: Data(contentsOf: url))
    }

    public func storm(_ category: StormCategory) -> Storm? {
        storms.first { $0.category == category }
    }

    /// "Fear", "Miedo". Falls back to English, then the raw value.
    public func name(of category: StormCategory, language: AppLanguage) -> String {
        guard let storm = storm(category) else { return category.rawValue.capitalized }
        return storm.name[language.rawValue] ?? storm.name["en"] ?? category.rawValue.capitalized
    }

    /// A storm of `count` pairs (clamped to 4 to 6), picked at random from the
    /// category and preferring pairs not in `avoiding` (recently played ids).
    /// Nil only when the category has fewer than 4 pairs.
    public func script(for category: StormCategory, language: AppLanguage, count: Int = 5,
                       avoiding: Set<String> = []) -> StormScript? {
        var generator = SystemRandomNumberGenerator()
        return script(for: category, language: language, count: count, avoiding: avoiding, using: &generator)
    }

    public func script<G: RandomNumberGenerator>(for category: StormCategory, language: AppLanguage,
                                                 count: Int = 5, avoiding: Set<String> = [],
                                                 using generator: inout G) -> StormScript? {
        guard let storm = storm(category), storm.pairs.count >= StormRules.pairRange.lowerBound else { return nil }
        let wanted = min(max(count, StormRules.pairRange.lowerBound), StormRules.pairRange.upperBound)
        let fresh = storm.pairs.filter { !avoiding.contains($0.id) }.shuffled(using: &generator)
        let used = storm.pairs.filter { avoiding.contains($0.id) }.shuffled(using: &generator)
        let chosen = Array((fresh + used).prefix(wanted))
        return StormScript(name: name(of: category, language: language), category: category,
                           language: language, source: .library, pairs: chosen.map { $0.pair(language) })
    }
}
