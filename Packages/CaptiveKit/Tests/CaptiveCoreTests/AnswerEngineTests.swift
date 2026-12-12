import XCTest
@testable import CaptiveCore

/// The answer fallback chain: providers in order, one overall deadline, every
/// pick checked against the library, and the curated pick when all else fails.
final class AnswerEngineTests: XCTestCase {

    private var library: AnswerLibrary!

    override func setUpWithError() throws {
        library = try Fixtures.library()
    }

    private func engine(_ providers: [AnswerProvider], deadline: TimeInterval = 3) -> AnswerEngine {
        AnswerEngine(library: library, providers: providers, deadline: deadline)
    }

    private let fallsApart = AnswerRequest(thought: "What if everything falls apart?")

    // MARK: - Fixture

    func testFixtureHasPairsForEveryTopic() {
        XCTAssertEqual(library.version, 1)
        for topic in Topic.allCases {
            XCTAssertFalse(library.pairs(for: topic).isEmpty, "No fixture pairs for \(topic.rawValue)")
        }
    }

    // MARK: - Fallback chain

    func testThrowingProviderFallsThroughToCurated() async {
        let answer = await engine([ThrowingProvider(), CuratedAnswerProvider()]).answer(for: fallsApart)
        XCTAssertEqual(answer.source, .curated)
        XCTAssertEqual(answer.pair.topic, .fearOfFuture)
        XCTAssertFalse(answer.isTailored)
    }

    func testNilProviderMovesToTheNextProvider() async {
        let pick = AnswerSelection(topic: .shame, pairID: "shame_01")
        let answer = await engine([NilProvider(), FixedProvider(source: .claude, selection: pick), CuratedAnswerProvider()])
            .answer(for: AnswerRequest(thought: "I feel so guilty"))
        XCTAssertEqual(answer.source, .claude)
        XCTAssertEqual(answer.pair.id, "shame_01")
    }

    func testEveryProviderNilFallsBackToCurated() async {
        let answer = await engine([NilProvider(), NilProvider()]).answer(for: fallsApart)
        XCTAssertEqual(answer.source, .curated)
        XCTAssertEqual(answer.pair.topic, .fearOfFuture)
    }

    func testSlowProviderPastDeadlineFallsBackToCuratedWithoutTailoring() async {
        let pick = AnswerSelection(topic: .shame, pairID: "shame_01",
                                   tailoredDeclaration: "There is no condemnation for me in Christ Jesus today.")
        let start = Date()
        let answer = await engine([SlowProvider(delay: 5, selection: pick), CuratedAnswerProvider()], deadline: 0.3)
            .answer(for: fallsApart)
        let elapsed = Date().timeIntervalSince(start)

        XCTAssertLessThan(elapsed, 2, "The deadline must bound the wait")
        XCTAssertEqual(answer.source, .curated)
        XCTAssertEqual(answer.pair.topic, .fearOfFuture)
        XCTAssertFalse(answer.isTailored)
        XCTAssertGreaterThanOrEqual(answer.latencyMs, 250)
    }

    func testDeadlineHoldsEvenWhenAProviderIgnoresCancellation() async {
        let pick = AnswerSelection(topic: .shame, pairID: "shame_01")
        let start = Date()
        let answer = await engine([UncooperativeProvider(delay: 2, selection: pick)], deadline: 0.3)
            .answer(for: fallsApart)
        XCTAssertLessThan(Date().timeIntervalSince(start), 1.5)
        XCTAssertEqual(answer.source, .curated)
    }

    func testFastProviderBeatsTheDeadline() async {
        let pick = AnswerSelection(topic: .shame, pairID: "shame_02")
        let answer = await engine([SlowProvider(source: .foundationModels, delay: 0.05, selection: pick)], deadline: 2)
            .answer(for: AnswerRequest(thought: "my past haunts me"))
        XCTAssertEqual(answer.source, .foundationModels)
        XCTAssertEqual(answer.pair.id, "shame_02")
    }

    func testUnknownPairIDIsRejected() async {
        let pick = AnswerSelection(topic: .anxiety, pairID: "made_up_pair",
                                   tailoredDeclaration: "Do not be anxious about anything.")
        let answer = await engine([FixedProvider(selection: pick), CuratedAnswerProvider()]).answer(for: fallsApart)
        XCTAssertEqual(answer.source, .curated)
        XCTAssertNotEqual(answer.pair.id, "made_up_pair")
        XCTAssertNotNil(library.pair(id: answer.pair.id))
    }

    func testTopicThatDoesNotMatchThePairIsRejected() async {
        let pick = AnswerSelection(topic: .moneyWorries, pairID: "anxiety_01")
        let answer = await engine([FixedProvider(selection: pick), CuratedAnswerProvider()]).answer(for: fallsApart)
        XCTAssertEqual(answer.source, .curated)
        XCTAssertEqual(answer.pair.topic, .fearOfFuture)
    }

    func testVerseTextAlwaysComesFromTheLibrary() async throws {
        let pick = AnswerSelection(topic: .overthinking, pairID: "overthinking_01")
        let answer = await engine([FixedProvider(selection: pick)]).answer(for: AnswerRequest(thought: "my mind won't stop"))
        let libraryPair = try XCTUnwrap(library.pair(id: "overthinking_01"))
        XCTAssertEqual(answer.pair, libraryPair)
        XCTAssertEqual(answer.pair.verseText, libraryPair.verseText)
    }

    func testEmptyLibraryStillAnswers() async {
        let empty = AnswerEngine(library: AnswerLibrary(pairs: []), providers: [CuratedAnswerProvider()], deadline: 1)
        let answer = await empty.answer(for: fallsApart)
        XCTAssertEqual(answer.pair, AnswerEngine.builtInPair)
        XCTAssertEqual(answer.source, .curated)
    }

    // MARK: - Tailoring

    func testLightTailoringIsAccepted() async {
        let tailored = "I take every thought about this job interview captive to obey Christ."
        let pick = AnswerSelection(topic: .overthinking, pairID: "overthinking_01", tailoredDeclaration: tailored)
        let answer = await engine([FixedProvider(selection: pick)])
            .answer(for: AnswerRequest(thought: "I keep replaying my job interview"))
        XCTAssertTrue(answer.isTailored)
        XCTAssertEqual(answer.declaration, tailored)
        XCTAssertEqual(answer.pair.declaration, "I take every thought captive to obey Christ.")
    }

    func testRewrittenDeclarationIsRejected() async {
        let pick = AnswerSelection(topic: .overthinking, pairID: "overthinking_01",
                                   tailoredDeclaration: "You are amazing and everything will be fine forever.")
        let answer = await engine([FixedProvider(selection: pick)]).answer(for: AnswerRequest(thought: "racing thoughts"))
        XCTAssertFalse(answer.isTailored)
        XCTAssertEqual(answer.declaration, answer.pair.declaration)
        XCTAssertEqual(answer.source, .claude, "The pick stands; only the tailoring is dropped")
    }

    func testAcceptedTailoringBounds() {
        let original = "I take every thought captive to obey Christ."
        XCTAssertNil(AnswerEngine.acceptedTailoring(nil, of: original))
        XCTAssertNil(AnswerEngine.acceptedTailoring("   ", of: original))
        XCTAssertNil(AnswerEngine.acceptedTailoring(original, of: original))
        XCTAssertNil(AnswerEngine.acceptedTailoring("I take every thought captive.\nAnd more.", of: original))
        XCTAssertNil(AnswerEngine.acceptedTailoring(original + String(repeating: " and again", count: 10), of: original))
        XCTAssertNil(AnswerEngine.acceptedTailoring("Peace.", of: original))
        XCTAssertEqual(AnswerEngine.acceptedTailoring("  I take every thought about money captive to obey Christ. ", of: original),
                       "I take every thought about money captive to obey Christ.")
    }

    // MARK: - Recent pairs

    func testRecentlyShownPairIsSwappedWithinItsTopic() async {
        let pick = AnswerSelection(topic: .anxiety, pairID: "anxiety_01",
                                   tailoredDeclaration: "I give every worry about tomorrow to God with thanks, and I am at peace.")
        let request = AnswerRequest(thought: "I'm so anxious", excludedPairIDs: ["anxiety_01"])
        let answer = await engine([FixedProvider(selection: pick)]).answer(for: request)
        XCTAssertEqual(answer.pair.topic, .anxiety)
        XCTAssertNotEqual(answer.pair.id, "anxiety_01")
        XCTAssertFalse(answer.isTailored, "Tailoring written for another declaration is dropped")
        XCTAssertEqual(answer.source, .claude)
    }

    func testRecentPairIsKeptWhenTheTopicHasNoOthers() async {
        let pick = AnswerSelection(topic: .anxiety, pairID: "anxiety_01")
        let allAnxiety = Set(library.pairs(for: .anxiety).map(\.id))
        let answer = await engine([FixedProvider(selection: pick)])
            .answer(for: AnswerRequest(thought: "I'm so anxious", excludedPairIDs: allAnxiety))
        XCTAssertEqual(answer.pair.id, "anxiety_01")
    }

    // MARK: - Curated provider and classifier

    func testOnboardingExamplesClassifyToTheirTopic() {
        let classifier = KeywordTopicClassifier(library: library)
        for topic in Topic.allCases {
            XCTAssertEqual(classifier.classify(topic.exampleThought, preferred: []), topic,
                           "\"\(topic.exampleThought)\" should be \(topic.rawValue)")
        }
    }

    func testClassifierUsesPreferredTopicsForNoMatchAndTies() {
        let classifier = KeywordTopicClassifier()
        XCTAssertEqual(classifier.classify("xyzzy plugh", preferred: [.shame, .anxiety]), .shame)
        XCTAssertEqual(classifier.classify("xyzzy plugh", preferred: []), .anxiety)
        // "panic" (anxiety) and "money" (money worries) tie on length 5.
        let tied = classifier.scores(for: "panic money")
        XCTAssertEqual(tied[.anxiety], 5)
        XCTAssertEqual(tied[.moneyWorries], 5)
        XCTAssertEqual(classifier.classify("panic money", preferred: [.moneyWorries]), .moneyWorries)
        XCTAssertEqual(classifier.classify("panic money", preferred: []), .anxiety)
    }

    func testClassifierMatchesWordStartsNotSubstrings() {
        let classifier = KeywordTopicClassifier()
        // "bill" must not fire inside "skills"; "pay" does start "payment".
        XCTAssertEqual(classifier.scores(for: "my skills")[.moneyWorries], 0)
        XCTAssertGreaterThan(classifier.scores(for: "the payment is late")[.moneyWorries] ?? 0, 0)
    }

    func testCuratedPickIsDeterministicAndRelevant() async throws {
        let provider = CuratedAnswerProvider()
        let first = try await provider.select(for: fallsApart, from: library)
        let second = try await provider.select(for: fallsApart, from: library)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first?.pairID, "fear_of_future_03")
        XCTAssertNil(first?.tailoredDeclaration)
    }

    func testCuratedPickSkipsRecentPairs() {
        let request = AnswerRequest(thought: "What if everything falls apart?", excludedPairIDs: ["fear_of_future_03"])
        XCTAssertEqual(CuratedAnswerProvider.pick(for: request, in: library)?.id, "fear_of_future_02")
    }

    func testCuratedReturnsNilOnlyForAnEmptyLibrary() async throws {
        let none = try await CuratedAnswerProvider().select(for: fallsApart, from: AnswerLibrary(pairs: []))
        XCTAssertNil(none)
        let some = try await CuratedAnswerProvider().select(for: AnswerRequest(thought: ""), from: library)
        XCTAssertNotNil(some)
    }

    // MARK: - Deadline helper

    func testWithDeadlineReturnsTheValueWhenFast() async {
        let value: Int? = await AnswerEngine.withDeadline(1) { 42 }
        XCTAssertEqual(value, 42)
    }

    func testWithDeadlineReturnsNilWhenSlow() async {
        let value: Int? = await AnswerEngine.withDeadline(0.05) {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            return 42
        }
        XCTAssertNil(value)
    }
}
