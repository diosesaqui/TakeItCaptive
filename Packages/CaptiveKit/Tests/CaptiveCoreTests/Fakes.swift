import Foundation
import XCTest
@testable import CaptiveCore

// MARK: - Fixture library

enum Fixtures {
    /// A few real pairs per topic (verse text copied from SpeakLife's
    /// declarations v10). Lives in Tests/CaptiveCoreTests/Resources, copied
    /// into the test bundle by `resources: [.copy("Resources")]`.
    static func library() throws -> AnswerLibrary {
        let url = try XCTUnwrap(
            Bundle.module.url(forResource: "fixture_library", withExtension: "json", subdirectory: "Resources")
                ?? Bundle.module.url(forResource: "fixture_library", withExtension: "json"),
            "fixture_library.json is missing from the test bundle"
        )
        return try AnswerLibrary(data: Data(contentsOf: url))
    }

    static func answer(_ pair: AnswerPair, thought: String = "A thought", source: AnswerSource = .curated) -> Answer {
        Answer(thought: thought, pair: pair, declaration: pair.declaration,
               isTailored: false, source: source, latencyMs: 5)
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

/// Counts calls and delegates to a real engine (or the curated pick).
final class SpyAnswers: AnswerProducing, @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    private var lastRequestStored: AnswerRequest?
    private let engine: AnswerEngine

    init(library: AnswerLibrary) {
        self.engine = AnswerEngine(library: library, providers: [CuratedAnswerProvider()], deadline: 3)
    }

    var calls: Int {
        lock.lock(); defer { lock.unlock() }
        return count
    }

    var lastRequest: AnswerRequest? {
        lock.lock(); defer { lock.unlock() }
        return lastRequestStored
    }

    func answer(for request: AnswerRequest) async -> Answer {
        record(request)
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
    var source: AnswerSource = .foundationModels
    func select(for request: AnswerRequest, from library: AnswerLibrary) async throws -> AnswerSelection? {
        throw FakeError.boom
    }
}

struct NilProvider: AnswerProvider {
    var source: AnswerSource = .foundationModels
    func select(for request: AnswerRequest, from library: AnswerLibrary) async throws -> AnswerSelection? {
        nil
    }
}

struct FixedProvider: AnswerProvider {
    var source: AnswerSource = .claude
    let selection: AnswerSelection?
    func select(for request: AnswerRequest, from library: AnswerLibrary) async throws -> AnswerSelection? {
        selection
    }
}

struct SlowProvider: AnswerProvider {
    var source: AnswerSource = .claude
    let delay: TimeInterval
    let selection: AnswerSelection
    func select(for request: AnswerRequest, from library: AnswerLibrary) async throws -> AnswerSelection? {
        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        return selection
    }
}

/// Ignores cancellation entirely: the engine must still return at its deadline.
struct UncooperativeProvider: AnswerProvider {
    var source: AnswerSource = .foundationModels
    let delay: TimeInterval
    let selection: AnswerSelection
    func select(for request: AnswerRequest, from library: AnswerLibrary) async throws -> AnswerSelection? {
        let end = Date().addingTimeInterval(delay)
        while Date() < end {
            if Task.isCancelled {
                blockBriefly()
            } else {
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
        }
        return selection
    }
}

/// Blocks the calling thread for a moment (sync, so it can be called from an
/// async context without tripping the no-async rule on Thread.sleep).
private func blockBriefly() {
    Thread.sleep(forTimeInterval: 0.02)
}
