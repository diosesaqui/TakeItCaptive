import Foundation

/// The two spoken lines of a library pair in one language.
public struct PairLines: Codable, Equatable, Hashable, Sendable {
    /// Name it.
    public let rebuke: String
    /// Beat it.
    public let declaration: String

    public init(rebuke: String, declaration: String) {
        self.rebuke = rebuke
        self.declaration = declaration
    }
}

/// One reviewed pair from `answer_library_v2.json`:
///
/// ```json
/// {"id":"fear-001","terrain":"fear","reference":"ISA 26:3",
///  "en":{"rebuke":"...","declaration":"..."},
///  "es":{"rebuke":"...","declaration":"..."},
///  "keywords":{"en":["..."],"es":["..."]}}
/// ```
///
/// Scripture text is not in the file: the reference is looked up in the
/// bundled Bible for the user's language.
public struct LibraryPair: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let terrain: Terrain
    public let reference: VerseReference
    public let en: PairLines?
    public let es: PairLines?
    /// Words and short phrases that suggest this pair fits a thought, per
    /// language. They also join the terrain classifier's lexicon.
    public let keywords: Keywords

    public struct Keywords: Codable, Equatable, Hashable, Sendable {
        public let en: [String]
        public let es: [String]

        public init(en: [String] = [], es: [String] = []) {
            self.en = en
            self.es = es
        }

        enum CodingKeys: String, CodingKey { case en, es }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            en = try c.decodeIfPresent([String].self, forKey: .en) ?? []
            es = try c.decodeIfPresent([String].self, forKey: .es) ?? []
        }

        public subscript(language: AppLanguage) -> [String] {
            switch language {
            case .en: return en
            case .es: return es
            }
        }
    }

    public init(id: String, terrain: Terrain, reference: VerseReference,
                en: PairLines?, es: PairLines?, keywords: Keywords = Keywords()) {
        self.id = id
        self.terrain = terrain
        self.reference = reference
        self.en = en
        self.es = es
        self.keywords = keywords
    }

    enum CodingKeys: String, CodingKey {
        case id, terrain, reference, en, es, keywords
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        terrain = try c.decode(Terrain.self, forKey: .terrain)
        reference = try c.decode(VerseReference.self, forKey: .reference)
        en = try c.decodeIfPresent(PairLines.self, forKey: .en)
        es = try c.decodeIfPresent(PairLines.self, forKey: .es)
        keywords = try c.decodeIfPresent(Keywords.self, forKey: .keywords) ?? Keywords()
    }

    /// The lines in a language, or nil when this pair has none (or empty ones).
    public func lines(_ language: AppLanguage) -> PairLines? {
        let lines: PairLines?
        switch language {
        case .en: lines = en
        case .es: lines = es
        }
        guard let lines,
              !lines.rebuke.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !lines.declaration.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return lines
    }
}

/// The reviewed verse-and-declaration library, loaded once from the bundled
/// versioned JSON. Content changes ship as a new JSON file, never as code.
///
/// Decoding is per pair: a pair with a typo (an unknown terrain, a reference
/// that is not USFM) is dropped and counted in `droppedPairCount`, so one bad
/// line never empties the whole fallback.
public struct AnswerLibrary: Sendable {
    public static let currentFileName = "answer_library_v2"

    public let version: Int
    public let pairs: [LibraryPair]
    /// Pairs in the file that could not be read, plus duplicate ids.
    public let droppedPairCount: Int
    private let byID: [String: LibraryPair]

    public init(version: Int = 2, pairs: [LibraryPair], droppedPairCount: Int = 0) {
        // The first occurrence of an id wins.
        var seen = Set<String>()
        let unique = pairs.filter { seen.insert($0.id).inserted }
        self.version = version
        self.pairs = unique
        self.droppedPairCount = droppedPairCount + (pairs.count - unique.count)
        self.byID = Dictionary(unique.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    public init(data: Data) throws {
        let file = try JSONDecoder().decode(LibraryFile.self, from: data)
        let pairs = file.pairs.compactMap(\.pair)
        self.init(version: file.version, pairs: pairs, droppedPairCount: file.pairs.count - pairs.count)
    }

    /// Loads `answer_library_v2.json` (or another name) from a bundle.
    public static func bundled(named name: String = currentFileName, in bundle: Bundle = .main) throws -> AnswerLibrary {
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try AnswerLibrary(data: Data(contentsOf: url))
    }

    public func pair(id: String) -> LibraryPair? { byID[id] }

    public func pairs(in terrain: Terrain) -> [LibraryPair] {
        pairs.filter { $0.terrain == terrain }
    }

    /// Pairs in a terrain that have lines in the language.
    public func pairs(in terrain: Terrain, language: AppLanguage) -> [LibraryPair] {
        pairs.filter { $0.terrain == terrain && $0.lines(language) != nil }
    }

    public func hasPairs(in language: AppLanguage) -> Bool {
        pairs.contains { $0.lines(language) != nil }
    }

    // MARK: - File

    private struct LibraryFile: Decodable {
        let version: Int
        let pairs: [LossyPair]
    }

    /// Decodes one pair, or nil without failing the whole file.
    private struct LossyPair: Decodable {
        let pair: LibraryPair?
        init(from decoder: Decoder) throws {
            pair = try? LibraryPair(from: decoder)
        }
    }
}
