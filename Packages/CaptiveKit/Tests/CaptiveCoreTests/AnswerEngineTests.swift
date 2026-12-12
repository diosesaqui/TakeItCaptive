import XCTest
@testable import CaptiveCore

/// The answer chain: Claude first, the reviewed library behind it, one overall
/// deadline, house rules on every written line, verse text only from the
/// bundled Bible, and a decline that stays a decline.
final class AnswerEngineTests: XCTestCase {

    private var library: AnswerLibrary!

    override func setUpWithError() throws {
        library = try Fixtures.library()
    }

    /// The given providers, then the library provider, as the app wires them.
    private func engine(_ providers: [AnswerProvider], verses: FakeVerses = FakeVerses(),
                        library: AnswerLibrary? = nil, deadline: TimeInterval = 3) -> AnswerEngine {
        let lib = library ?? self.library!
        return AnswerEngine(library: lib, providers: providers + [LibraryAnswerProvider(library: lib)],
                            verses: verses, deadline: deadline)
    }

    private let interview = AnswerRequest(thought: "I have a job interview tomorrow and I'm scared")

    /// A written answer that passes every house rule.
    private func written(rebuke: String = "Interview, you have no hold on my tomorrow.",
                         declaration: String = "I walk into that room with the calm of Christ, and I am ready.",
                         reference: String? = "PSA 34:18",
                         terrain: Terrain = .fear,
                         language: AppLanguage = .en) -> ProviderReply {
        .written(WrittenAnswer(terrain: terrain, rebuke: rebuke, declaration: declaration,
                               reference: reference.flatMap { VerseReference($0) }, language: language))
    }

    private func fetchAnswer(from engine: AnswerEngine, for request: AnswerRequest,
                        file: StaticString = #filePath, line: UInt = #line) async throws -> Answer {
        let outcome = await engine.answer(for: request)
        guard case .answered(let answer) = outcome else {
            XCTFail("Expected an answer, got \(outcome)", file: file, line: line)
            throw FakeError.boom
        }
        return answer
    }

    // MARK: - Fixture

    func testFixtureHasPairsForEveryTerrainInBothLanguages() {
        XCTAssertEqual(library.version, 2)
        XCTAssertEqual(library.droppedPairCount, 0)
        for terrain in Terrain.allCases {
            XCTAssertFalse(library.pairs(in: terrain, language: .en).isEmpty, "No English pairs for \(terrain)")
            XCTAssertFalse(library.pairs(in: terrain, language: .es).isEmpty, "No Spanish pairs for \(terrain)")
        }
    }

    // MARK: - Claude's answer

    func testWrittenAnswerIsUsedWithTheVerseFromTheBible() async throws {
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: written())]), for: interview)
        XCTAssertEqual(answer.source, .claude)
        XCTAssertEqual(answer.terrain, .fear)
        XCTAssertEqual(answer.language, .en)
        XCTAssertEqual(answer.rebuke, "Interview, you have no hold on my tomorrow.")
        XCTAssertEqual(answer.declaration, "I walk into that room with the calm of Christ, and I am ready.")
        XCTAssertEqual(answer.reference, Fixtures.ref("PSA 34:18"))
        XCTAssertEqual(answer.verseText, "[en] text of PSA 34:18")
        XCTAssertEqual(answer.referenceDisplay, "en:PSA 34:18")
        XCTAssertEqual(answer.translation, "BSB")
        XCTAssertNil(answer.pairID)
        XCTAssertFalse(answer.usedReviewedLines)
        XCTAssertEqual(answer.thought, interview.thought)
    }

    func testSpanishWrittenAnswerUsesTheSpanishBible() async throws {
        let request = AnswerRequest(thought: "Tengo una entrevista mañana y tengo miedo", language: .es)
        let reply = written(rebuke: "Entrevista, no tienes poder sobre mi mañana.",
                            declaration: "Entro a esa sala con la calma de Cristo, y estoy listo.",
                            language: .es)
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: reply)]), for: request)
        XCTAssertEqual(answer.source, .claude)
        XCTAssertEqual(answer.language, .es)
        XCTAssertEqual(answer.verseText, "[es] text of PSA 34:18")
        XCTAssertEqual(answer.translation, "RV1909")
        XCTAssertFalse(answer.usedReviewedLines)
    }

    // MARK: - Declines

    func testDeclineStaysADeclineWithNoFallbackAnswer() async {
        let outcome = await engine([FixedProvider(reply: .declined(message: "Not this one."))]).answer(for: interview)
        XCTAssertEqual(outcome, .declined(message: "Not this one."))
    }

    // MARK: - House rules

    func testRebukeThatAsksInsteadOfCommandingIsReplacedByTheReviewedRebuke() async throws {
        let reply = written(rebuke: "God, please take this fear away from me.")
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: reply)]), for: interview)
        XCTAssertEqual(answer.rebuke, "Fear, you have no hold on my future.") // fear-001, first by id
        XCTAssertEqual(answer.declaration, "I walk into that room with the calm of Christ, and I am ready.")
        XCTAssertEqual(answer.reference, Fixtures.ref("PSA 34:18"))
        XCTAssertEqual(answer.source, .claude)
        XCTAssertTrue(answer.usedReviewedLines)
    }

    func testRebukeAimedAtAPersonIsReplaced() async throws {
        let reply = written(rebuke: "Husband, you stop drinking right now.")
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: reply)]), for: interview)
        XCTAssertEqual(answer.rebuke, "Fear, you have no hold on my future.")
    }

    func testFutureTenseDeclarationIsReplacedWithTheReviewedPairAndItsVerse() async throws {
        let reply = written(declaration: "I will walk into that room tomorrow with the calm of Christ inside me.")
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: reply)]), for: interview)
        XCTAssertEqual(answer.rebuke, "Interview, you have no hold on my tomorrow.")
        XCTAssertEqual(answer.declaration, "God keeps my mind in perfect peace, because I trust in Him today.")
        XCTAssertEqual(answer.reference, Fixtures.ref("ISA 26:3"))
        XCTAssertEqual(answer.verseText, "[en] text of ISA 26:3")
        XCTAssertEqual(answer.pairID, "fear-001")
        XCTAssertEqual(answer.source, .claude)
        XCTAssertTrue(answer.usedReviewedLines)
    }

    func testDeclarationThatNamesTheRebukedThingIsReplaced() async throws {
        let reply = written(declaration: "I walk into this interview with the calm of Christ, and I am ready.")
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: reply)]), for: interview)
        XCTAssertEqual(answer.pairID, "fear-001")
        XCTAssertEqual(answer.reference, Fixtures.ref("ISA 26:3"))
    }

    func testDeclarationThatNamesALowThingIsReplaced() async throws {
        let reply = written(declaration: "I am not afraid of this room, because Christ is with me today.")
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: reply)]), for: interview)
        XCTAssertEqual(answer.pairID, "fear-001")
    }

    // MARK: - Verse lookup

    func testReferenceNotInTheBibleFallsBackToTheLibraryPair() async throws {
        let verses = FakeVerses(missing: ["PSA 34:18"])
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: written())], verses: verses), for: interview)
        XCTAssertEqual(answer.reference, Fixtures.ref("ISA 26:3"))
        XCTAssertEqual(answer.declaration, "God keeps my mind in perfect peace, because I trust in Him today.")
        XCTAssertEqual(answer.rebuke, "Interview, you have no hold on my tomorrow.")
        XCTAssertTrue(answer.usedReviewedLines)
    }

    func testUnparseableReferenceFallsBackToTheLibraryPair() async throws {
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: written(reference: nil))]), for: interview)
        XCTAssertEqual(answer.reference, Fixtures.ref("ISA 26:3"))
    }

    func testLibraryPairWhoseVerseIsMissingIsSkipped() async throws {
        let verses = FakeVerses(missing: ["PSA 34:18", "ISA 26:3"])
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: written())], verses: verses), for: interview)
        XCTAssertEqual(answer.pairID, "fear-002")
        XCTAssertEqual(answer.reference, Fixtures.ref("PHP 4:6-7"))
    }

    func testVerseTextNeverComesFromTheProvider() async throws {
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: written())]), for: interview)
        XCTAssertTrue(answer.verseText.hasPrefix("[en] text of"))
    }

    // MARK: - Fallback chain

    func testThrowingProviderFallsThroughToTheLibrary() async throws {
        let answer = try await fetchAnswer(from: engine([ThrowingProvider()]), for: interview)
        XCTAssertEqual(answer.source, .library)
        XCTAssertNotNil(answer.pairID)
        XCTAssertFalse(answer.usedReviewedLines)
    }

    func testNilProviderMovesToTheNextProvider() async throws {
        let answer = try await fetchAnswer(from: engine([NilProvider(), FixedProvider(reply: written())]), for: interview)
        XCTAssertEqual(answer.source, .claude)
    }

    func testEmptyWrittenAnswerMovesOn() async throws {
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: written(rebuke: "", declaration: ""))]), for: interview)
        XCTAssertEqual(answer.source, .library)
    }

    func testSpanishFallbackChoosesBySentenceAndSpeaksSpanish() async throws {
        let request = AnswerRequest(thought: "No tengo dinero para pagar la renta", language: .es)
        let answer = try await fetchAnswer(from: engine([ThrowingProvider()]), for: request)
        XCTAssertEqual(answer.terrain, .lack)
        XCTAssertEqual(answer.pairID, "lack-001")
        XCTAssertEqual(answer.language, .es)
        XCTAssertEqual(answer.rebuke, "Escasez, no tienes derecho sobre mi casa. Vete ya.")
        XCTAssertEqual(answer.verseText, "[es] text of PHP 4:19")
    }

    func testLibraryWithoutSpanishLinesAnswersInEnglish() async throws {
        let englishOnly = AnswerLibrary(pairs: library.pairs.map {
            LibraryPair(id: $0.id, terrain: $0.terrain, reference: $0.reference, en: $0.en, es: nil, keywords: $0.keywords)
        })
        let request = AnswerRequest(thought: "No tengo dinero", language: .es)
        let answer = try await fetchAnswer(from: engine([ThrowingProvider()], library: englishOnly), for: request)
        XCTAssertEqual(answer.language, .en)
        XCTAssertEqual(answer.terrain, .lack)
    }

    func testEmptyLibraryStillAnswersWithTheBuiltInPair() async throws {
        let empty = AnswerLibrary(pairs: [])
        let answer = try await fetchAnswer(from: engine([ThrowingProvider()], library: empty), for: interview)
        XCTAssertEqual(answer.reference, AnswerEngine.builtInReference)
        XCTAssertEqual(answer.declaration, AnswerEngine.builtInDeclaration(.en))
        XCTAssertEqual(answer.verseText, "[en] text of 2CO 5:17")
        XCTAssertEqual(answer.rebuke, answer.terrain.builtInRebuke(.en))
        XCTAssertEqual(answer.source, .library)
    }

    func testEmptyLibraryRepairsABadLineWithBuiltInLines() async throws {
        let empty = AnswerLibrary(pairs: [])
        let reply = written(rebuke: "Please help me.", declaration: "Maybe it works out.")
        let answer = try await fetchAnswer(from: engine([FixedProvider(reply: reply)], library: empty), for: interview)
        XCTAssertEqual(answer.rebuke, Terrain.fear.builtInRebuke(.en))
        XCTAssertEqual(answer.declaration, AnswerEngine.builtInDeclaration(.en))
        XCTAssertEqual(answer.source, .claude)
    }

    // MARK: - Deadline

    func testSlowProviderPastTheDeadlineFallsBackToTheLibrary() async throws {
        let slow = SlowProvider(delay: 2, reply: written())
        let start = Date()
        let answer = try await fetchAnswer(from: engine([slow], deadline: 0.2), for: interview)
        XCTAssertEqual(answer.source, .library)
        XCTAssertLessThan(Date().timeIntervalSince(start), 1.5)
    }

    func testDeadlineHoldsEvenWhenAProviderIgnoresCancellation() async throws {
        let stubborn = UncooperativeProvider(delay: 2, reply: written())
        let start = Date()
        let answer = try await fetchAnswer(from: engine([stubborn], deadline: 0.2), for: interview)
        XCTAssertEqual(answer.source, .library)
        XCTAssertLessThan(Date().timeIntervalSince(start), 1.5)
    }

    func testFastProviderBeatsTheDeadline() async throws {
        let quick = SlowProvider(delay: 0.01, reply: written())
        let answer = try await fetchAnswer(from: engine([quick], deadline: 2), for: interview)
        XCTAssertEqual(answer.source, .claude)
        XCTAssertGreaterThanOrEqual(answer.latencyMs, 0)
    }

    // MARK: - Library picks

    func testRecentlyShownPairIsSkippedWithinItsTerrain() async throws {
        let request = AnswerRequest(thought: "I'm afraid something bad will happen", excludedPairIDs: ["fear-001"])
        let answer = try await fetchAnswer(from: engine([ThrowingProvider()]), for: request)
        XCTAssertEqual(answer.terrain, .fear)
        XCTAssertEqual(answer.pairID, "fear-002")
    }

    func testRecentPairIsKeptWhenTheTerrainHasNoOthers() async throws {
        let request = AnswerRequest(thought: "I'm afraid something bad will happen",
                                    excludedPairIDs: ["fear-001", "fear-002", "fear-003"])
        let answer = try await fetchAnswer(from: engine([ThrowingProvider()]), for: request)
        XCTAssertEqual(answer.pairID, "fear-001")
    }

    func testLibraryPickIsDeterministicAndRelevant() async throws {
        let request = AnswerRequest(thought: "I'm afraid of the test results from my biopsy")
        let first = try await fetchAnswer(from: engine([]), for: request)
        let second = try await fetchAnswer(from: engine([]), for: request)
        XCTAssertEqual(first.terrain, .sickness)
        XCTAssertEqual(first.pairID, "sickness-001") // "test results" is its keyword
        XCTAssertEqual(first.pairID, second.pairID)
    }

    func testUnplaceableThoughtUsesThePreferredTerrain() async throws {
        let request = AnswerRequest(thought: "hmm", preferredTerrains: [.lack])
        let answer = try await fetchAnswer(from: engine([]), for: request)
        XCTAssertEqual(answer.terrain, .lack)
    }

    func testLibraryProviderReturnsNilOnlyForAnEmptyLibrary() async throws {
        let none = try await LibraryAnswerProvider(library: AnswerLibrary(pairs: [])).write(for: interview)
        XCTAssertNil(none)
        let some = try await LibraryAnswerProvider(library: library).write(for: AnswerRequest(thought: ""))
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
