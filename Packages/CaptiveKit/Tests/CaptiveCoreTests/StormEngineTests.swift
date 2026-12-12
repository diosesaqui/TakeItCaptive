import XCTest
@testable import CaptiveCore

/// Claude first, then the reviewed library, inside one deadline: a storm round
/// never fails, a crisis stays a crisis, a decline offers the library.
final class StormEngineTests: XCTestCase {

    private var library: StormLibrary!

    override func setUpWithError() throws {
        library = try StormFixtures.library()
    }

    private func engine(_ providers: [StormProvider], verses: FakeVerses = FakeVerses(),
                        library: StormLibrary? = nil, deadline: TimeInterval = 3) -> StormEngine {
        StormEngine(library: library ?? self.library!, providers: providers, verses: verses, deadline: deadline)
    }

    private let sonIsSick = StormRequest(stormText: "My son is sick and the doctors don't know why",
                                         language: .en, fallbackCategory: .health)

    private func script(_ outcome: StormOutcome, file: StaticString = #filePath, line: UInt = #line) throws -> StormScript {
        guard case .ready(let script) = outcome else {
            XCTFail("Expected a storm, got \(outcome)", file: file, line: line)
            throw FakeError.boom
        }
        return script
    }

    // MARK: - Claude's storm

    func testValidWrittenStormIsUsed() async throws {
        let pairs = StormFixtures.validPairs(5)
        let reply = StormReply.written(name: "  Sickness ", category: .health, pairs: pairs)
        let storm = try script(await engine([StormFixedProvider(reply: reply)]).storm(for: sonIsSick))
        XCTAssertEqual(storm.source, .claude)
        XCTAssertEqual(storm.name, "Sickness")
        XCTAssertEqual(storm.category, .health)
        XCTAssertEqual(storm.language, .en)
        XCTAssertEqual(storm.pairs, pairs)
    }

    func testWrittenStormDropsBrokenPairsAndCapsAtSix() async throws {
        var pairs = StormFixtures.validPairs(7)
        pairs.insert(StormFixtures.beggingPair(), at: 0)
        let reply = StormReply.written(name: "Sickness", category: .health, pairs: pairs)
        let storm = try script(await engine([StormFixedProvider(reply: reply)]).storm(for: sonIsSick))
        XCTAssertEqual(storm.source, .claude)
        XCTAssertEqual(storm.pairs, StormFixtures.validPairs(6))
    }

    func testWrittenStormFallsBackToTheRequestsCategoryAndTheLibraryName() async throws {
        let reply = StormReply.written(name: "   ", category: nil, pairs: StormFixtures.validPairs(4))
        let storm = try script(await engine([StormFixedProvider(reply: reply)]).storm(for: sonIsSick))
        XCTAssertEqual(storm.source, .claude)
        XCTAssertEqual(storm.category, .health)
        XCTAssertEqual(storm.name, "Health")
    }

    func testLongNamesAreCut() async throws {
        let long = String(repeating: "Storm ", count: 20)
        let reply = StormReply.written(name: long, category: .fear, pairs: StormFixtures.validPairs(4))
        let storm = try script(await engine([StormFixedProvider(reply: reply)]).storm(for: sonIsSick))
        XCTAssertEqual(storm.name.count, 40)
    }

    func testFewerThanFourValidPairsPlaysTheLibrary() async throws {
        let pairs = StormFixtures.validPairs(3) + [StormFixtures.beggingPair(1), StormFixtures.beggingPair(2)]
        let reply = StormReply.written(name: "Sickness", category: .fear, pairs: pairs)
        let storm = try script(await engine([StormFixedProvider(reply: reply)]).storm(for: sonIsSick))
        XCTAssertEqual(storm.source, .library)
        XCTAssertEqual(storm.category, .health, "The request's fallback storm, not Claude's category")
        XCTAssertEqual(storm.name, "Health")
        XCTAssertTrue((4...6).contains(storm.pairs.count))
        XCTAssertTrue(storm.pairs.allSatisfy { $0.id?.hasPrefix("health-") == true })
    }

    func testPairsWithVersesTheBibleLacksDoNotCount() async throws {
        let pairs = StormFixtures.validPairs(4, reference: "JER 30:17")
        let reply = StormReply.written(name: "Sickness", category: .health, pairs: pairs)
        let verses = FakeVerses(missing: ["JER 30:17"])
        let storm = try script(await engine([StormFixedProvider(reply: reply)], verses: verses).storm(for: sonIsSick))
        XCTAssertEqual(storm.source, .library)
    }

    func testSpanishStormIsCheckedInSpanish() async throws {
        let request = StormRequest(stormText: "Tengo miedo", language: .es, fallbackCategory: .fear)
        let english = StormReply.written(name: "Miedo", category: .fear, pairs: StormFixtures.validPairs(5))
        let storm = try script(await engine([StormFixedProvider(reply: english)]).storm(for: request))
        XCTAssertEqual(storm.source, .library, "English declarations fail the Spanish rules")
        XCTAssertEqual(storm.language, .es)
        XCTAssertEqual(storm.name, "Miedo")
    }

    // MARK: - Crisis and decline

    func testCrisisStaysACrisis() async {
        let outcome = await engine([StormFixedProvider(reply: .crisis)]).storm(for: sonIsSick)
        XCTAssertEqual(outcome, .crisis)
    }

    func testDeclineStaysADecline() async {
        let outcome = await engine([StormFixedProvider(reply: .declined)]).storm(for: sonIsSick)
        XCTAssertEqual(outcome, .declined)
    }

    // MARK: - Fallbacks

    func testNilProviderPlaysTheLibrary() async throws {
        let storm = try script(await engine([StormNilProvider()]).storm(for: sonIsSick))
        XCTAssertEqual(storm.source, .library)
        XCTAssertEqual(storm.category, .health)
    }

    func testThrowingProviderPlaysTheLibrary() async throws {
        let storm = try script(await engine([StormThrowingProvider()]).storm(for: sonIsSick))
        XCTAssertEqual(storm.source, .library)
    }

    func testNoProvidersPlaysTheLibrary() async throws {
        let storm = try script(await engine([]).storm(for: sonIsSick))
        XCTAssertEqual(storm.source, .library)
    }

    func testChainMovesPastAFailedProvider() async throws {
        let reply = StormReply.written(name: "Sickness", category: .health, pairs: StormFixtures.validPairs(4))
        let storm = try script(await engine([StormThrowingProvider(), StormNilProvider(),
                                             StormFixedProvider(reply: reply)]).storm(for: sonIsSick))
        XCTAssertEqual(storm.source, .claude)
    }

    func testSlowProviderLosesToTheDeadline() async throws {
        let reply = StormReply.written(name: "Sickness", category: .health, pairs: StormFixtures.validPairs(5))
        let started = Date()
        let storm = try script(await engine([StormSlowProvider(delay: 3, reply: reply)], deadline: 0.2)
            .storm(for: sonIsSick))
        XCTAssertEqual(storm.source, .library)
        XCTAssertLessThan(Date().timeIntervalSince(started), 2, "Returned at the deadline, not after Claude")
    }

    func testRecentPairsAreAvoided() async throws {
        // The fixture has 6 health pairs and a storm takes 5, so only one can be skipped.
        let avoiding: Set<String> = ["health-01"]
        for _ in 0..<10 {
            let storm = try script(await engine([StormNilProvider()]).storm(for: sonIsSick, avoiding: avoiding))
            XCTAssertTrue(Set(storm.pairs.compactMap(\.id)).isDisjoint(with: avoiding))
        }
    }

    // MARK: - Library storms

    func testMissingLibraryStormFallsBackToFear() throws {
        let storm = try script(engine([]).libraryStorm(.grief, language: .en))
        XCTAssertEqual(storm.category, .fear)
        XCTAssertEqual(storm.source, .library)
    }

    func testBuiltInStormWhenTheLibraryIsEmpty() throws {
        let empty = engine([], library: StormLibrary(storms: []))
        let english = try script(empty.libraryStorm(.health, language: .en))
        XCTAssertEqual(english, StormEngine.builtInStorm(.en).withID(english.id))
        XCTAssertEqual(english.name, "Fear")
        XCTAssertEqual(english.pairs.count, 4)
        let spanish = try script(empty.libraryStorm(.health, language: .es))
        XCTAssertEqual(spanish.name, "Miedo")
        XCTAssertEqual(spanish.language, .es)
        XCTAssertEqual(spanish.source, .library)
    }

    func testBuiltInStormPlaysWhenClaudeFailsAndTheLibraryIsEmpty() async throws {
        let storm = try script(await engine([StormNilProvider()], library: StormLibrary(storms: []))
            .storm(for: sonIsSick))
        XCTAssertEqual(storm.name, "Fear")
        XCTAssertEqual(storm.category, .fear)
    }

    // MARK: - Cards

    func testCardsLookUpEachVerse() throws {
        let script = StormScript(name: "Sickness", category: .health, language: .en, source: .claude, pairs: [
            StormPair(lie: "One lie here.", reference: StormFixtures.ref("JER 30:17"), declaration: "First."),
            StormPair(lie: "Two lie here.", reference: StormFixtures.ref("PHP 4:6-7"), declaration: "Second."),
        ])
        let cards = engine([]).cards(for: script)
        XCTAssertEqual(cards.map(\.id), [0, 1])
        XCTAssertEqual(cards[0].lie, "One lie here.")
        XCTAssertEqual(cards[0].declaration, "First.")
        XCTAssertEqual(cards[0].verseText, "[en] text of JER 30:17")
        XCTAssertEqual(cards[0].referenceDisplay, "en:JER 30:17")
        XCTAssertEqual(cards[0].translation, "BSB")
        XCTAssertEqual(cards[1].reference, StormFixtures.ref("PHP 4:6-7"))
    }

    func testCardsDropPairsWithMissingVersesAndRenumber() throws {
        let script = StormScript(name: "Miedo", category: .fear, language: .es, source: .library, pairs: [
            StormPair(lie: "Uno.", reference: StormFixtures.ref("ISA 41:10"), declaration: "A."),
            StormPair(lie: "Dos.", reference: StormFixtures.ref("PSA 23:4"), declaration: "B."),
            StormPair(lie: "Tres.", reference: StormFixtures.ref("JHN 14:27"), declaration: "C."),
        ])
        let cards = engine([], verses: FakeVerses(missing: ["PSA 23:4"])).cards(for: script)
        XCTAssertEqual(cards.map(\.declaration), ["A.", "C."])
        XCTAssertEqual(cards.map(\.id), [0, 1])
        XCTAssertEqual(cards[1].verseText, "[es] text of JHN 14:27")
        XCTAssertEqual(cards[1].translation, "RV1909")
    }
}

private extension StormScript {
    /// The same script with another id, to compare two built-in storms.
    func withID(_ id: UUID) -> StormScript {
        StormScript(id: id, name: name, category: category, language: language, source: source, pairs: pairs)
    }
}
