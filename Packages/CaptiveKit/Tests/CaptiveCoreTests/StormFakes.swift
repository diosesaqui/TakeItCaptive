import Foundation
import XCTest
@testable import CaptiveCore

// MARK: - Fixtures

/// Storm mode fixtures. Prefixed so they cannot collide with `Fixtures` and
/// the other helpers of this target.
enum StormFixtures {

    /// Two storms (fear, health) of six reviewed pairs each, English and
    /// Spanish, in the exact `storm_library.json` schema. Lives in
    /// Tests/CaptiveCoreTests/Resources.
    static func library() throws -> StormLibrary {
        let url = try XCTUnwrap(
            Bundle.module.url(forResource: "fixture_storm_library", withExtension: "json", subdirectory: "Resources")
                ?? Bundle.module.url(forResource: "fixture_storm_library", withExtension: "json"),
            "fixture_storm_library.json is missing from the test bundle"
        )
        return try StormLibrary(data: Data(contentsOf: url))
    }

    /// A fixed Gregorian calendar in UTC, so day boundaries never move.
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    static let hour: TimeInterval = 3600

    static func ref(_ usfm: String) -> VerseReference {
        VerseReference(usfm)!
    }

    /// Lies that pass `StormHouseRules.followsLieRules`.
    static let lies = [
        "You are not going to get better.",
        "There is no way out of this.",
        "You are on your own now.",
        "Nothing is going to change.",
        "This is how it ends for you.",
        "No one is coming to help.",
        "You will always be stuck here.",
        "It is too late for you.",
    ]

    /// Distinct last words, so each generated declaration is different.
    static let endings = ["today", "tonight", "always", "here", "now", "still", "again", "daily"]

    /// `count` pairs that pass every storm house rule in English (12-word
    /// declarations, first person, present tense), all on one verse.
    static func validPairs(_ count: Int, reference: String = "JER 30:17") -> [StormPair] {
        (0..<count).map { index in
            StormPair(lie: lies[index % lies.count], reference: ref(reference),
                      declaration: "I am held by God and His peace guards my heart \(endings[index % endings.count]).")
        }
    }

    /// A pair whose declaration begs ("Please"), so the house rules drop it.
    static func beggingPair(_ index: Int = 0) -> StormPair {
        StormPair(lie: lies[index % lies.count], reference: ref("PSA 23:4"),
                  declaration: "Please God, take this storm away from me and give me your peace.")
    }

    /// Cards for a round. The text does not matter to `StormRound`.
    static func cards(_ count: Int) -> [StormCard] {
        (0..<count).map { index in
            StormCard(id: index, lie: "Lie \(index)", declaration: "Declaration \(index)",
                      reference: ref("ISA 41:10"), verseText: "Verse \(index)",
                      referenceDisplay: "Isaiah 41:10", translation: "BSB")
        }
    }

    static func script(pairs: Int = 4, language: AppLanguage = .en) -> StormScript {
        StormScript(name: "Fear", category: .fear, language: language, source: .library,
                    pairs: validPairs(pairs))
    }

    static func round(cards count: Int, isComeback: Bool = false) -> StormRound {
        StormRound(script: script(pairs: count), cards: cards(count), isComeback: isComeback)
    }
}

/// A deterministic random number generator (SplitMix64) for library picks.
struct StormSeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

// MARK: - Storm providers

struct StormFixedProvider: StormProvider {
    let reply: StormReply?
    func writeStorm(for request: StormRequest) async throws -> StormReply? {
        reply
    }
}

struct StormNilProvider: StormProvider {
    func writeStorm(for request: StormRequest) async throws -> StormReply? {
        nil
    }
}

struct StormThrowingProvider: StormProvider {
    func writeStorm(for request: StormRequest) async throws -> StormReply? {
        throw FakeError.boom
    }
}

/// Answers only after `delay`; a cancellable sleep, like a slow network call.
struct StormSlowProvider: StormProvider {
    let delay: TimeInterval
    let reply: StormReply
    func writeStorm(for request: StormRequest) async throws -> StormReply? {
        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        return reply
    }
}
