import XCTest
@testable import CaptiveCore

/// "Whose voice is this?" (the sort before the answer) and "It came back"
/// (one tap when a saved thought returns).
final class DiscernmentTests: XCTestCase {

    private var library: AnswerLibrary!
    private let fixedNow = Date(timeIntervalSince1970: 1_800_000_000)
    private let day: TimeInterval = 24 * 3600

    override func setUpWithError() throws {
        library = try Fixtures.library()
    }

    private struct Harness {
        let service: CaptureService
        let storage: InMemoryStorage
        let analytics: FakeAnalytics
        let answers: SpyAnswers
    }

    private func makeHarness(subscribed: Bool = true,
                             records: [ThoughtRecord] = [],
                             fixedOutcome: AnswerOutcome? = nil,
                             safety: SafetyChecking = SafetyService()) -> Harness {
        let storage = InMemoryStorage(records: records)
        let analytics = FakeAnalytics()
        let answers = SpyAnswers(library: library, fixed: fixedOutcome)
        let now = fixedNow
        let service = CaptureService(safety: safety,
                                     answers: answers,
                                     storage: storage,
                                     entitlements: FakeEntitlements(subscribed: subscribed),
                                     settings: FakeSettings(),
                                     analytics: analytics,
                                     language: { .en },
                                     now: { now })
        return Harness(service: service, storage: storage, analytics: analytics, answers: answers)
    }

    private func savedRecord(returns: [Date] = []) throws -> ThoughtRecord {
        let pair = try XCTUnwrap(library.pair(id: "fear-001"))
        let lines = try XCTUnwrap(pair.lines(.en))
        return ThoughtRecord(text: "earlier thought", terrain: pair.terrain, language: .en,
                             rebuke: lines.rebuke, reference: pair.reference, pairID: pair.id,
                             verseText: "verse", verseReference: pair.reference.usfm,
                             translation: "BSB", declaration: lines.declaration,
                             createdAt: fixedNow.addingTimeInterval(-30 * day), returnDates: returns)
    }

    // MARK: - Verdicts

    func testVerdictRawValuesArePinned() {
        // Stored in Core Data, sent to the proxy and to analytics.
        XCTAssertEqual(VoiceVerdict.god.rawValue, "god")
        XCTAssertEqual(VoiceVerdict.mine.rawValue, "mine")
        XCTAssertEqual(VoiceVerdict.notMine.rawValue, "not_mine")
        XCTAssertEqual(VoiceVerdict.allCases.count, 3)
    }

    func testOnlyNotMineIsRebuked() {
        XCTAssertTrue(VoiceVerdict.notMine.rebukes)
        XCTAssertFalse(VoiceVerdict.god.rebukes)
        XCTAssertFalse(VoiceVerdict.mine.rebukes)
    }

    func testSortedAnswerKeepsRebukeOnlyForNotMine() throws {
        let pair = try XCTUnwrap(library.pair(id: "fear-001"))
        let answer = Fixtures.answer(pair)
        XCTAssertFalse(answer.rebuke.isEmpty)

        let notMine = answer.sorted(as: .notMine)
        XCTAssertEqual(notMine.rebuke, answer.rebuke)
        XCTAssertEqual(notMine.verdict, .notMine)

        for verdict in [VoiceVerdict.god, .mine] {
            let sorted = answer.sorted(as: verdict)
            XCTAssertEqual(sorted.rebuke, "", "\(verdict) is never rebuked")
            XCTAssertEqual(sorted.verdict, verdict)
            XCTAssertEqual(sorted.declaration, answer.declaration)
            XCTAssertEqual(sorted.verseText, answer.verseText)
            XCTAssertEqual(sorted.reference, answer.reference)
        }

        XCTAssertEqual(answer.sorted(as: nil), answer, "an unsorted answer is unchanged")
    }

    // MARK: - Sorted submit

    func testSortedSubmitSendsVerdictAndTracksThoughtSorted() async throws {
        let h = makeHarness()
        let outcome = await h.service.submit(thought: "I can't do this", inputMethod: .typed, isOnboarding: false,
                                             sort: ThoughtSort(verdict: .mine, testsOpened: true))
        guard case .answered(let answer) = outcome else { return XCTFail("Expected an answer, got \(outcome)") }

        XCTAssertEqual(h.answers.lastRequest?.verdict, .mine)
        XCTAssertEqual(answer.verdict, .mine)
        XCTAssertEqual(answer.rebuke, "")

        let sorted = h.analytics.events.filter { $0.name == "thought_sorted" }
        XCTAssertEqual(sorted.count, 1)
        XCTAssertEqual(sorted.first?.properties["verdict"], "mine")
        XCTAssertEqual(sorted.first?.properties["tests_opened"], "true")
        XCTAssertEqual(sorted.first?.properties["terrain"], answer.terrain.rawValue)
    }

    func testUnsortedSubmitTracksNoSort() async {
        let h = makeHarness()
        _ = await h.service.submit(thought: "I can't do this", inputMethod: .typed, isOnboarding: false)
        XCTAssertNil(h.answers.lastRequest?.verdict)
        XCTAssertFalse(h.analytics.names.contains("thought_sorted"))
    }

    func testCrisisWinsOverTheSort() async {
        let h = makeHarness(safety: FixedSafety(verdict: .crisis))
        let outcome = await h.service.submit(thought: "anything", inputMethod: .typed, isOnboarding: false,
                                             sort: ThoughtSort(verdict: .notMine, testsOpened: false))
        XCTAssertEqual(outcome, .crisis)
        XCTAssertEqual(h.answers.calls, 0)
        XCTAssertFalse(h.analytics.names.contains("thought_sorted"))
    }

    func testSortPastTheAllowanceStillCountsTheSort() async throws {
        // A free user past the free answers still practiced the sort.
        let h = makeHarness(subscribed: false, records: [try savedRecord(), try savedRecord()])
        let outcome = await h.service.submit(thought: "Nobody wants me", inputMethod: .typed, isOnboarding: false,
                                             sort: ThoughtSort(verdict: .notMine, testsOpened: false))
        XCTAssertEqual(outcome, .needsPaywall)
        let sorted = h.analytics.events.filter { $0.name == "thought_sorted" }
        XCTAssertEqual(sorted.count, 1)
        XCTAssertNil(sorted.first?.properties["terrain"])
    }

    func testSortedCaptureStoresTheVerdict() async throws {
        let h = makeHarness()
        let outcome = await h.service.submit(thought: "Start the business", inputMethod: .typed, isOnboarding: false,
                                             sort: ThoughtSort(verdict: .god, testsOpened: false))
        guard case .answered(let answer) = outcome else { return XCTFail("Expected an answer") }
        let result = try await h.service.completeCapture(answer, holdDurationMs: 900, isOnboarding: false)
        XCTAssertEqual(result.record.verdict, .god)
        XCTAssertEqual(result.record.rebuke, "")
        XCTAssertEqual(result.record.returnDates, [])
    }

    // MARK: - It came back

    func testMarkCameBackRecordsDateAndTracks() async throws {
        let saved = try savedRecord()
        let h = makeHarness(records: [saved])

        let first = try await h.service.markCameBack(thoughtID: saved.id)
        XCTAssertEqual(first.returnDates, [fixedNow])
        let second = try await h.service.markCameBack(thoughtID: saved.id)
        XCTAssertEqual(second.returnDates.count, 2)
        XCTAssertEqual(second.recurrence.times, 2)

        let recurred = h.analytics.events.filter { $0.name == "thought_recurred" }
        XCTAssertEqual(recurred.map { $0.properties["times_returned"] }, ["1", "2"])
        XCTAssertEqual(recurred.first?.properties["terrain"], saved.terrain?.rawValue)
        // Never the thought's text.
        for event in recurred {
            XCTAssertFalse(event.properties.values.contains("earlier thought"))
        }
    }

    func testMarkCameBackDoesNotCountASpeaking() async throws {
        let saved = try savedRecord()
        let h = makeHarness(records: [saved])
        let updated = try await h.service.markCameBack(thoughtID: saved.id)
        XCTAssertEqual(updated.timesSpoken, saved.timesSpoken)
        XCTAssertFalse(h.analytics.names.contains("declaration_spoken"))
    }

    // MARK: - Recurrence math

    func testRecurrenceSummaryCountsAndLast() {
        let dates = [fixedNow.addingTimeInterval(-6 * day), fixedNow.addingTimeInterval(-20 * day)]
        let summary = RecurrenceSummary(returnDates: dates)
        XCTAssertEqual(summary.times, 2)
        XCTAssertEqual(summary.last, dates[0], "the newest return, whatever order they came in")
        XCTAssertTrue(summary.hasReturned)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        XCTAssertEqual(summary.daysSinceLast(now: fixedNow, calendar: calendar), 6)
    }

    func testRecurrenceWithNoReturns() {
        let summary = RecurrenceSummary(returnDates: [])
        XCTAssertEqual(summary.times, 0)
        XCTAssertNil(summary.last)
        XCTAssertNil(summary.daysSinceLast(now: fixedNow))
        XCTAssertFalse(summary.hasReturned)
        XCTAssertEqual(summary.weeklyCounts(weeks: 4, now: fixedNow), [0, 0, 0, 0])
        XCTAssertFalse(summary.isFading(now: fixedNow))
    }

    func testWeeklyCountsAreOldestFirstRollingWeeks() {
        let dates = [
            fixedNow.addingTimeInterval(-1 * day),   // last 7 days
            fixedNow.addingTimeInterval(-2 * day),   // last 7 days
            fixedNow.addingTimeInterval(-9 * day),   // 1 week back
            fixedNow.addingTimeInterval(-25 * day),  // 3 weeks back
            fixedNow.addingTimeInterval(-60 * day),  // outside 6 weeks
            fixedNow.addingTimeInterval(3600),       // clock change: counts as now
        ]
        let summary = RecurrenceSummary(returnDates: dates)
        XCTAssertEqual(summary.weeklyCounts(weeks: 6, now: fixedNow), [0, 0, 1, 0, 1, 3])
        XCTAssertEqual(summary.weeklyCounts(weeks: 0, now: fixedNow), [])
        XCTAssertEqual(summary.returns(within: 7 * day, now: fixedNow), 3)
    }

    func testFadingMeansFewerReturnsLately() {
        let fading = RecurrenceSummary(returnDates: [
            fixedNow.addingTimeInterval(-15 * day), fixedNow.addingTimeInterval(-16 * day),
            fixedNow.addingTimeInterval(-22 * day), fixedNow.addingTimeInterval(-3 * day),
        ])
        XCTAssertTrue(fading.isFading(now: fixedNow))

        let growing = RecurrenceSummary(returnDates: [
            fixedNow.addingTimeInterval(-1 * day), fixedNow.addingTimeInterval(-2 * day),
            fixedNow.addingTimeInterval(-20 * day),
        ])
        XCTAssertFalse(growing.isFading(now: fixedNow))
    }

    func testRecordSortsReturnDates() {
        let later = fixedNow
        let earlier = fixedNow.addingTimeInterval(-day)
        let record = ThoughtRecord(text: "t", verseText: "", verseReference: "", translation: "",
                                   declaration: "d", returnDates: [later, earlier])
        XCTAssertEqual(record.returnDates, [earlier, later])
        XCTAssertNil(record.verdict)
    }

    // MARK: - Analytics names

    func testDiscernmentEventNamesAndProperties() {
        let sorted = AnalyticsEvent.thoughtSorted(verdict: .notMine, testsOpened: false, terrain: .fear)
        XCTAssertEqual(sorted.name, "thought_sorted")
        XCTAssertEqual(sorted.properties, ["verdict": "not_mine", "tests_opened": "false", "terrain": "fear"])
        XCTAssertEqual(AnalyticsEvent.thoughtSorted(verdict: .god, testsOpened: true, terrain: nil).properties,
                       ["verdict": "god", "tests_opened": "true"])

        let recurred = AnalyticsEvent.thoughtRecurred(terrain: .lack, timesReturned: 4)
        XCTAssertEqual(recurred.name, "thought_recurred")
        XCTAssertEqual(recurred.properties, ["terrain": "lack", "times_returned": "4"])
    }
}
