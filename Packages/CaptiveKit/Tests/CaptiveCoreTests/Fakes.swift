import Foundation
import XCTest
@testable import CaptiveCore

// MARK: - Fixture library

enum Fixtures {
    /// Two or three reviewed pairs per terrain, English and Spanish, in the
    /// exact `answer_library_v2.json` schema. Lives in
    /// Tests/CaptiveCoreTests/Fixtures, copied into the test bundle by
    /// `resources: [.copy("Fixtures")]`.
    static func library() throws -> AnswerLibrary {
        let url = try XCTUnwrap(
            Bundle.module.url(forResource: "fixture_library", withExtension: "json", subdirectory: "Fixtures")
                ?? Bundle.module.url(forResource: "fixture_library", withExtension: "json"),
            "fixture_library.json is missing from the test bundle"
        )
        return try AnswerLibrary(data: Data(contentsOf: url))
    }

    /// An answer built from a library pair, as the engine would build it.
    static func answer(_ pair: LibraryPair, thought: String = "A thought", language: AppLanguage = .en,
                       source: AnswerSource = .library) -> Answer {
        let lines = pair.lines(language)!
        let verses = FakeVerses()
        return Answer(thought: thought, terrain: pair.terrain, language: language,
                      rebuke: lines.rebuke, declaration: lines.declaration, reference: pair.reference,
                      verseText: verses.verseText(for: pair.reference, language: language) ?? "",
                      referenceDisplay: verses.displayReference(pair.reference, language: language),
                      translation: verses.translationCode(for: language),
                      source: source, latencyMs: 5, pairID: pair.id)
    }

    static func ref(_ usfm: String) -> VerseReference {
        VerseReference(usfm)!
    }
}

/// A Bible that knows every reference except those listed as missing. The
/// text names the language and reference, so tests can see where it came from.
struct FakeVerses: VerseLookup {
    var missing: Set<String> = []

    func verseText(for reference: VerseReference, language: AppLanguage) -> String? {
        missing.contains(reference.usfm) ? nil : "[\(language.rawValue)] text of \(reference.usfm)"
    }

    func displayReference(_ reference: VerseReference, language: AppLanguage) -> String {
        "\(language.rawValue):\(reference.book) \(reference.chapterAndVerseDisplay)"
    }

    func translationCode(for language: AppLanguage) -> String {
        language == .es ? "RV1909" : "BSB"
    }
}

enum FakeError: Error { case boom }

// MARK: - Storage

actor InMemoryStorage: StorageService {
    private(set) var records: [ThoughtRecord] = []
    private(set) var insertCount = 0

    init(records: [ThoughtRecord] = []) {
        self.records = records
    }

    func allThoughts() async throws -> [ThoughtRecord] {
        records.sorted { $0.createdAt > $1.createdAt }
    }

    func thought(id: UUID) async throws -> ThoughtRecord? {
        records.first { $0.id == id }
    }

    func insert(_ record: ThoughtRecord) async throws {
        insertCount += 1
        records.append(record)
    }

    @discardableResult
    func recordSpoken(thoughtID: UUID, at date: Date) async throws -> ThoughtRecord {
        guard let index = records.firstIndex(where: { $0.id == thoughtID }) else { throw FakeError.boom }
        records[index].timesSpoken += 1
        records[index].lastSpokenAt = date
        return records[index]
    }

    func setOvercome(thoughtID: UUID, _ overcome: Bool, at date: Date) async throws {
        guard let index = records.firstIndex(where: { $0.id == thoughtID }) else { throw FakeError.boom }
        records[index].isOvercome = overcome
        records[index].overcomeAt = overcome ? date : nil
    }

    @discardableResult
    func recordReturn(thoughtID: UUID, at date: Date) async throws -> ThoughtRecord {
        guard let index = records.firstIndex(where: { $0.id == thoughtID }) else { throw FakeError.boom }
        records[index].returnDates.append(date)
        records[index].returnDates.sort()
        return records[index]
    }
}

// MARK: - Settings

final class FakeSettings: SettingsStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: UserSettings

    init(_ settings: UserSettings = UserSettings()) {
        self.stored = settings
    }

    var settings: UserSettings {
        lock.lock(); defer { lock.unlock() }
        return stored
    }

    func update(_ change: (inout UserSettings) -> Void) {
        lock.lock(); defer { lock.unlock() }
        change(&stored)
    }
}

// MARK: - Analytics

final class FakeAnalytics: AnalyticsTracking, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [AnalyticsEvent] = []

    var events: [AnalyticsEvent] {
        lock.lock(); defer { lock.unlock() }
        return stored
    }

    var names: [String] { events.map(\.name) }

    func track(_ event: AnalyticsEvent) {
        lock.lock(); defer { lock.unlock() }
        stored.append(event)
    }
}

// MARK: - Entitlements

struct FakeEntitlements: EntitlementChecking {
    var subscribed: Bool
    var isSubscribed: Bool {
        get async { subscribed }
    }
}

// MARK: - Answers

/// Counts calls and delegates to a real engine (library only), or returns a
/// fixed outcome.
final class SpyAnswers: AnswerProducing, @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    private var lastRequestStored: AnswerRequest?
    private let engine: AnswerEngine
    private let fixed: AnswerOutcome?

    init(library: AnswerLibrary, fixed: AnswerOutcome? = nil) {
        self.engine = AnswerEngine(library: library, providers: [LibraryAnswerProvider(library: library)],
                                   verses: FakeVerses(), deadline: 3)
        self.fixed = fixed
    }

    var calls: Int {
        lock.lock(); defer { lock.unlock() }
        return count
    }

    var lastRequest: AnswerRequest? {
        lock.lock(); defer { lock.unlock() }
        return lastRequestStored
    }

    func answer(for request: AnswerRequest) async -> AnswerOutcome {
        record(request)
        if let fixed { return fixed }
        return await engine.answer(for: request)
    }

    private func record(_ request: AnswerRequest) {
        lock.lock(); defer { lock.unlock() }
        count += 1
        lastRequestStored = request
    }
}

/// A safety check that always returns one verdict, for routing tests.
struct FixedSafety: SafetyChecking {
    let verdict: SafetyVerdict
    func assess(_ text: String) -> SafetyVerdict { verdict }
}

// MARK: - Providers

struct ThrowingProvider: AnswerProvider {
    var source: AnswerSource = .claude
    func write(for request: AnswerRequest) async throws -> ProviderReply? {
        throw FakeError.boom
    }
}

struct NilProvider: AnswerProvider {
    var source: AnswerSource = .claude
    func write(for request: AnswerRequest) async throws -> ProviderReply? {
        nil
    }
}

struct FixedProvider: AnswerProvider {
    var source: AnswerSource = .claude
    let reply: ProviderReply?
    func write(for request: AnswerRequest) async throws -> ProviderReply? {
        reply
    }
}

struct SlowProvider: AnswerProvider {
    var source: AnswerSource = .claude
    let delay: TimeInterval
    let reply: ProviderReply
    func write(for request: AnswerRequest) async throws -> ProviderReply? {
        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        return reply
    }
}

/// Ignores cancellation entirely: the engine must still return at its deadline.
struct UncooperativeProvider: AnswerProvider {
    var source: AnswerSource = .claude
    let delay: TimeInterval
    let reply: ProviderReply
    func write(for request: AnswerRequest) async throws -> ProviderReply? {
        let end = Date().addingTimeInterval(delay)
        while Date() < end {
            if Task.isCancelled {
                blockBriefly()
            } else {
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
        }
        return reply
    }
}

/// Blocks the calling thread for a moment (sync, so it can be called from an
/// async context without tripping the no-async rule on Thread.sleep).
private func blockBriefly() {
    Thread.sleep(forTimeInterval: 0.02)
}
