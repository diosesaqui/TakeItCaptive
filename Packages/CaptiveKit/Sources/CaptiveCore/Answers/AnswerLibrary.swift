import Foundation

/// The curated verse-and-declaration library, loaded once from the bundled
/// versioned JSON. Content changes ship as a new JSON file, never as code.
public struct AnswerLibrary: Sendable {
    public let version: Int
    public let pairs: [AnswerPair]
    private let byID: [String: AnswerPair]

    public init(version: Int = 1, pairs: [AnswerPair]) {
        self.version = version
        self.pairs = pairs
        self.byID = Dictionary(pairs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    public init(data: Data) throws {
        let file = try JSONDecoder().decode(AnswerLibraryFile.self, from: data)
        self.init(version: file.version, pairs: file.pairs)
    }

    /// Loads `answer_library_v1.json` (or another name) from a bundle.
    public static func bundled(named name: String = "answer_library_v1", in bundle: Bundle = .main) throws -> AnswerLibrary {
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try AnswerLibrary(data: Data(contentsOf: url))
    }

    public func pair(id: String) -> AnswerPair? { byID[id] }

    public func pairs(for topic: Topic) -> [AnswerPair] {
        pairs.filter { $0.topic == topic }
    }
}
