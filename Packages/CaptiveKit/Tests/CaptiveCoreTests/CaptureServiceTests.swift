import XCTest
@testable import CaptiveCore

/// Routing inside the core loop. The crisis path must never reach an answer,
/// a paywall, storage or the counter.
final class CaptureServiceTests: XCTestCase {

    private var library: AnswerLibrary!
    private let fixedNow = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUpWithError() throws {
        library = try Fixtures.library()
    }

    private struct Harness {
        let service: CaptureService
        let storage: InMemoryStorage
        let analytics: FakeAnalytics
        let answers: SpyAnswers
        let settings: FakeSettings
    }

    private func makeHarness(subscribed: Bool = false,
                             records: [ThoughtRecord] = [],
                             topics: [Topic] = [],
                             language: AppLanguage = .en,
                             fixedOutcome: AnswerOutcome? = nil,
                             safety: SafetyChecking = SafetyService()) -> Harness {
        let storage = InMemoryStorage(records: records)
        let analytics = FakeAnalytics()
        let answers = SpyAnswers(library: library, fixed: fixedOutcome)
        let settings = FakeSettings(UserSettings(topics: topics))
        let now = fixedNow
        let service = CaptureService(safety: safety,
                                     answers: answers,
                                     storage: storage,
                                     entitlements: FakeEntitlements(subscribed: subscribed),
                                     settings: settings,
                                     analytics: analytics,
                                     language: { language },
                                     now: { now })
        return Harness(service: service, storage: storage, analytics: analytics, answers: answers, settings: settings)
    }

    private func record(pairID: String = "fear-001", daysAgo: Double = 1,
                        isOnboarding: Bool = false, timesSpoken: Int = 1) throws -> ThoughtRecord {
        let pair = try XCTUnwrap(library.pair(id: pairID))
        let lines = try XCTUnwrap(pair.lines(.en))
        return ThoughtRecord(text: "earlier thought", terrain: pair.terrain, language: .en,
                             rebuke: lines.rebuke, reference: pair.reference, pairID: pair.id,
                             verseText: "verse", verseReference: pair.reference.usfm,
                             translation: "BSB", declaration: lines.declaration,
                             createdAt: fixedNow.addingTimeInterval(-daysAgo * 24 * 3600),
                             timesSpoken: timesSpoken, isOnboardingCapture: isOnboarding)
    }

    private func answered(_ outcome: CaptureOutcome, file: StaticString = #filePath, line: UInt = #line) -> Answer? {
        guard case .answered(let answer) = outcome else {
            XCTFail("Expected an answer, got \(outcome)", file: file, line: line)
            return nil
        }
        return answer
    }

    // MARK: - Crisis routing

    func testCrisisNeverReachesAnswersPaywallOrStorage() async throws {
        // Allowance already used up, so a paywall would show if crisis didn't come first.
        let h = makeHarness(subscribed: false, records: [try record(), try record(pairID: "condemnation-001")])

        let outcome = await h.service.submit(thought: "I want to kill myself", inputMethod: .typed, isOnboarding: false)

        XCTAssertEqual(outcome, .crisis)
        XCTAssertEqual(h.answers.calls, 0)
        let inserts = await h.storage.insertCount
        XCTAssertEqual(inserts, 0)
        XCTAssertEqual(h.analytics.names, ["safety_screen_shown"])
    }

    func testCrisisDuringOnboardingRoutesToCrisis() async {
        let h = makeHarness()
        let outcome = await h.service.submit(thought: "I don't want to live anymore", inputMethod: .voice, isOnboarding: true)
        XCTAssertEqual(outcome, .crisis)
        XCTAssertEqual(h.answers.calls, 0)
    }

    func testCrisisEntryIsNotCounted() async throws {
        let used = FreeAllowance.freeCapturesAfterOnboarding - 1
        let h = makeHarness(subscribed: false, records: try (0..<used).map { _ in try record() })
        _ = await h.service.submit(thought: "I'm suicidal", inputMethod: .typed, isOnboarding: false)
        _ = await h.service.submit(thought: "I'm suicidal", inputMethod: .typed, isOnboarding: false)

        // Crises not counted: the last free capture is still there.
        let outcome = await h.service.submit(thought: "What if everything falls apart?", inputMethod: .typed, isOnboarding: false)
        XCTAssertNotNil(answered(outcome))
        let stored = await h.storage.records.count
        XCTAssertEqual(stored, used)
    }

    func testSafetyRunsBeforeEverythingEvenWithAFakeVerdict() async {
        let h = makeHarness(subscribed: true, safety: FixedSafety(verdict: .crisis))
        let outcome = await h.service.submit(thought: "an ordinary thought", inputMethod: .typed, isOnboarding: false)
        XCTAssertEqual(outcome, .crisis)
        XCTAssertEqual(h.answers.calls, 0)
    }

    func testNoReviewPromptAfterACrisisThisSession() async throws {
        let h = makeHarness(subscribed: true, records: (0..<4).map { _ in try! record() })
        _ = await h.service.submit(thought: "I want to end my life", inputMethod: .typed, isOnboarding: false)

        let pair = try XCTUnwrap(library.pair(id: "fear-002"))
        let result = try await h.service.completeCapture(Fixtures.answer(pair), holdDurationMs: 900, isOnboarding: false)
        XCTAssertEqual(result.captureNumber, 5)
        XCTAssertNil(result.requestReview)
    }

    // MARK: - Allowance

    func testOnboardingCaptureIsFreeAndNeverCounts() async throws {
        let h = makeHarness(subscribed: false)

        let first = await h.service.submit(thought: "What if everything falls apart?", inputMethod: .typed, isOnboarding: true)
        let onboardingAnswer = try XCTUnwrap(answered(first))
        let onboardingResult = try await h.service.completeCapture(onboardingAnswer, holdDurationMs: 1200, isOnboarding: true)
        XCTAssertEqual(onboardingResult.captureNumber, 0)
        XCTAssertTrue(onboardingResult.record.isOnboardingCapture)
        XCTAssertEqual(onboardingResult.requestReview, .onboarding)

        for expected in 1...FreeAllowance.freeCapturesAfterOnboarding {
            let outcome = await h.service.submit(thought: "I'm so anxious", inputMethod: .typed, isOnboarding: false)
            let answer = try XCTUnwrap(answered(outcome))
            let result = try await h.service.completeCapture(answer, holdDurationMs: 800, isOnboarding: false)
            XCTAssertEqual(result.captureNumber, expected)
        }

        let blocked = await h.service.submit(thought: "I'm so anxious", inputMethod: .typed, isOnboarding: false)
        XCTAssertEqual(blocked, .needsPaywall)
        XCTAssertEqual(h.answers.calls, FreeAllowance.freeCapturesAfterOnboarding + 1,
                       "The paywall attempt never reaches the answer engine")
    }

    func testAnswersLeftUnspokenStillUseTheAllowance() async throws {
        let h = makeHarness(subscribed: false, records: [try record(isOnboarding: true, timesSpoken: 2)])

        for _ in 0..<FreeAllowance.freeCapturesAfterOnboarding {
            let outcome = await h.service.submit(thought: "I'm so anxious", inputMethod: .typed, isOnboarding: false)
            XCTAssertNotNil(answered(outcome))
            // They read the answer and leave without holding to speak it.
        }

        let blocked = await h.service.submit(thought: "I'm so anxious", inputMethod: .typed, isOnboarding: false)
        XCTAssertEqual(blocked, .needsPaywall)
        XCTAssertEqual(h.settings.settings.answersGivenAfterOnboarding, FreeAllowance.freeCapturesAfterOnboarding)
        let stored = await h.storage.records.count
        XCTAssertEqual(stored, 1, "Unspoken answers are never stored")
    }

    func testSettingsSavedBeforeTheAnswerCountStillLoad() throws {
        let old = #"{"name":"Ana","topics":[],"hardestHour":21,"remindersPerDay":5,"wakeHour":7,"sleepHour":22,"translation":"NIV","hasCompletedOnboarding":true,"remindersEnabled":false}"#
        let settings = try JSONDecoder().decode(UserSettings.self, from: Data(old.utf8))
        XCTAssertTrue(settings.hasCompletedOnboarding)
        XCTAssertEqual(settings.answersGivenAfterOnboarding, 0)
    }

    func testSubscriberIsNeverSentToThePaywall() async throws {
        let h = makeHarness(subscribed: true, records: (0..<12).map { _ in try! record(daysAgo: 30) })
        let outcome = await h.service.submit(thought: "I'm so anxious", inputMethod: .typed, isOnboarding: false)
        XCTAssertNotNil(answered(outcome))
    }

    func testPaywallTracksAnAttemptWithoutATopic() async throws {
        let h = makeHarness(subscribed: false, records: [try record(), try record()])
        let outcome = await h.service.submit(thought: "I'm so anxious", inputMethod: .voice, isOnboarding: false)
        XCTAssertEqual(outcome, .needsPaywall)
        XCTAssertEqual(h.analytics.events, [.captureSubmitted(terrain: nil, inputMethod: .voice,
                                                              isFirstCapture: false, language: .en),
                                            .answerLimitReached(answersUsed: 2)])
    }

    // MARK: - Answers

    func testAnswerRequestUsesLanguageTopicTerrainsAndRecentPairs() async throws {
        let recent = try record(pairID: "fear-001", daysAgo: 2)
        let old = try record(pairID: "lack-002", daysAgo: 20)
        var written = try record(pairID: "fear-002", daysAgo: 1)
        written.pairID = "" // Claude wrote it: no library pair to skip
        let h = makeHarness(subscribed: true, records: [recent, old, written],
                            topics: [.shame, .anxiety], language: .es)

        _ = await h.service.submit(thought: "  Tengo tanta ansiedad  ", inputMethod: .typed, isOnboarding: false)

        let request = try XCTUnwrap(h.answers.lastRequest)
        XCTAssertEqual(request.thought, "Tengo tanta ansiedad")
        XCTAssertEqual(request.language, .es)
        XCTAssertEqual(request.preferredTerrains, [.condemnation, .fear])
        XCTAssertEqual(request.excludedPairIDs, ["fear-001"])
    }

    func testAnsweredCaptureTracksTopicSourceAndNoText() async throws {
        let h = makeHarness(subscribed: false)
        let secret = "Zebra42 interview tomorrow what if it falls apart"
        let outcome = await h.service.submit(thought: secret, inputMethod: .voice, isOnboarding: false)
        let answer = try XCTUnwrap(answered(outcome))

        XCTAssertEqual(h.analytics.names, ["capture_submitted", "answer_shown"])
        XCTAssertEqual(h.analytics.events.first,
                       .captureSubmitted(terrain: answer.terrain, inputMethod: .voice, isFirstCapture: true, language: .en))
        XCTAssertEqual(h.analytics.events.last,
                       .answerShown(terrain: answer.terrain, source: .library, latencyMs: answer.latencyMs,
                                    language: .en, reviewedLines: false))
        for event in h.analytics.events {
            for value in event.properties.values {
                XCTAssertFalse(value.contains("Zebra42"), "Thought text leaked into \(event.name)")
                XCTAssertFalse(value.contains("interview"), "Thought text leaked into \(event.name)")
            }
        }
    }

    // MARK: - Declines

    func testDeclineReturnsTheMessageAndStoresNothing() async throws {
        let h = makeHarness(subscribed: false, fixedOutcome: .declined(message: "Not this one."))
        let outcome = await h.service.submit(thought: "Help me get back at my coworker", inputMethod: .typed,
                                             isOnboarding: false)
        XCTAssertEqual(outcome, .declined(message: "Not this one."))
        let stored = await h.storage.records.count
        XCTAssertEqual(stored, 0)
        XCTAssertEqual(h.analytics.names, ["capture_submitted", "answer_declined"])
        XCTAssertEqual(h.analytics.events.last, .answerDeclined(language: .en))

        // A decline uses up nothing: both free captures are still there.
        let next = await h.service.submit(thought: "I'm so anxious", inputMethod: .typed, isOnboarding: false)
        XCTAssertEqual(next, .declined(message: "Not this one."))
    }

    // MARK: - Speaking

    func testCompleteCaptureStoresTheThoughtAndCounts() async throws {
        let h = makeHarness(subscribed: true, records: [try record(timesSpoken: 4)])
        let answer = Answer(thought: "We're short this month", terrain: .lack, language: .es,
                            rebuke: "Escasez, no tienes derecho sobre mi casa.",
                            declaration: "Mi Dios suple cada necesidad que tengo conforme a sus riquezas.",
                            reference: Fixtures.ref("PHP 4:19"), verseText: "Mi Dios, pues, suplirá...",
                            referenceDisplay: "Filipenses 4:19", translation: "RV1909",
                            source: .claude, latencyMs: 120)

        let result = try await h.service.completeCapture(answer, holdDurationMs: 1500, isOnboarding: false)

        XCTAssertEqual(result.totalSpoken, 5)
        XCTAssertEqual(result.captureNumber, 2)
        XCTAssertEqual(result.record.text, "We're short this month")
        XCTAssertEqual(result.record.rebuke, "Escasez, no tienes derecho sobre mi casa.")
        XCTAssertEqual(result.record.declaration, "Mi Dios suple cada necesidad que tengo conforme a sus riquezas.")
        XCTAssertEqual(result.record.terrain, .lack)
        XCTAssertEqual(result.record.language, .es)
        XCTAssertEqual(result.record.reference, Fixtures.ref("PHP 4:19"))
        XCTAssertEqual(result.record.verseText, "Mi Dios, pues, suplirá...")
        XCTAssertEqual(result.record.verseReference, "Filipenses 4:19")
        XCTAssertEqual(result.record.translation, "RV1909")
        XCTAssertEqual(result.record.pairID, "")
        XCTAssertNil(result.record.topic)
        XCTAssertEqual(result.record.createdAt, fixedNow)
        XCTAssertEqual(h.analytics.events, [.declarationSpoken(terrain: .lack, holdDurationMs: 1500)])
        let stored = await h.storage.records.count
        XCTAssertEqual(stored, 2)
    }

    func testBridgeCardAfterThirdAndTenthCapture() async throws {
        let h = makeHarness(subscribed: true)
        let pair = try XCTUnwrap(library.pair(id: "fear-003"))
        var shownAt: [Int] = []
        for _ in 1...11 {
            let result = try await h.service.completeCapture(Fixtures.answer(pair), holdDurationMs: 700, isOnboarding: false)
            if result.showBridgeCard { shownAt.append(result.captureNumber) }
        }
        XCTAssertEqual(shownAt, [3, 10])
    }

    func testReviewAfterFifthCaptureWhenNoBridgeThisSession() async throws {
        let h = makeHarness(subscribed: true, records: (0..<4).map { _ in try! record() })
        let pair = try XCTUnwrap(library.pair(id: "fear-002"))
        let result = try await h.service.completeCapture(Fixtures.answer(pair), holdDurationMs: 700, isOnboarding: false)
        XCTAssertEqual(result.captureNumber, 5)
        XCTAssertEqual(result.requestReview, .fifthCapture)
        XCTAssertFalse(result.showBridgeCard)
    }

    func testNoReviewInTheSameSessionAsTheBridgeCard() async throws {
        let h = makeHarness(subscribed: true, records: (0..<2).map { _ in try! record() })
        let pair = try XCTUnwrap(library.pair(id: "fear-002"))
        let third = try await h.service.completeCapture(Fixtures.answer(pair), holdDurationMs: 700, isOnboarding: false)
        XCTAssertTrue(third.showBridgeCard)
        _ = try await h.service.completeCapture(Fixtures.answer(pair), holdDurationMs: 700, isOnboarding: false)
        let fifth = try await h.service.completeCapture(Fixtures.answer(pair), holdDurationMs: 700, isOnboarding: false)
        XCTAssertEqual(fifth.captureNumber, 5)
        XCTAssertNil(fifth.requestReview)

        await h.service.startNewSession()
        let sixth = try await h.service.completeCapture(Fixtures.answer(pair), holdDurationMs: 700, isOnboarding: false)
        XCTAssertNil(sixth.requestReview, "Only the 5th capture earns the second request")
    }

    func testSpeakAgainCountsWithoutANewCapture() async throws {
        let existing = try record(timesSpoken: 2)
        let h = makeHarness(subscribed: false, records: [existing, try record(pairID: "condemnation-001")])

        let result = try await h.service.speakAgain(thoughtID: existing.id, holdDurationMs: 650)

        XCTAssertEqual(result.record.timesSpoken, 3)
        XCTAssertEqual(result.record.lastSpokenAt, fixedNow)
        XCTAssertEqual(result.totalSpoken, 4)
        XCTAssertEqual(result.captureNumber, 0)
        XCTAssertFalse(result.showBridgeCard)
        XCTAssertNil(result.requestReview)
        XCTAssertEqual(h.analytics.events, [.declarationSpoken(terrain: .fear, holdDurationMs: 650)])
        let stored = await h.storage.records.count
        XCTAssertEqual(stored, 2)
    }

    func testSpeakingAVersionOneRecordTracksItsTopicsTerrain() async throws {
        let legacy = ThoughtRecord(text: "old thought", topic: .moneyWorries, pairID: "money_worries_01",
                                   verseText: "And my God will meet all your needs...", verseReference: "Philippians 4:19",
                                   translation: "NIV", declaration: "God supplies every need I have.",
                                   createdAt: fixedNow.addingTimeInterval(-3600))
        let h = makeHarness(subscribed: true, records: [legacy])
        let result = try await h.service.speakAgain(thoughtID: legacy.id, holdDurationMs: 400)
        XCTAssertEqual(result.record.rebuke, "")
        XCTAssertEqual(h.analytics.events, [.declarationSpoken(terrain: .lack, holdDurationMs: 400)])
    }

    func testSetOvercome() async throws {
        let existing = try record()
        let h = makeHarness(records: [existing])
        try await h.service.setOvercome(thoughtID: existing.id, true)
        let updated = try await h.storage.thought(id: existing.id)
        XCTAssertEqual(updated?.isOvercome, true)
        XCTAssertEqual(updated?.overcomeAt, fixedNow)
    }
}
