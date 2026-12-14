import XCTest
@testable import CaptiveCore

/// A storm belongs to the day it was started, on the phone's own clock.
final class StormDayTests: XCTestCase {

    private let calendar = StormFixtures.calendar
    private let last = StormFixtures.script()

    private func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    func testNoStormYet() {
        XCTAssertEqual(StormDay.opening(last: nil, startedAt: nil, calendar: calendar), .first)
    }

    func testTheSameDayOpensTodaysStormAgain() {
        XCTAssertEqual(StormDay.opening(last: last, startedAt: StormFixtures.date(2026, 3, 10, 0, 1),
                                        now: StormFixtures.date(2026, 3, 10, 23, 59), calendar: calendar),
                       .again(last))
    }

    func testANewDayAsksEvenMinutesLater() {
        XCTAssertEqual(StormDay.opening(last: last, startedAt: StormFixtures.date(2026, 3, 10, 23, 59),
                                        now: StormFixtures.date(2026, 3, 11, 0, 1), calendar: calendar),
                       .ask(last: last))
    }

    func testTheSameClockTimeOnAnotherDayAsks() {
        XCTAssertEqual(StormDay.opening(last: last, startedAt: StormFixtures.date(2026, 3, 10, 9),
                                        now: StormFixtures.date(2026, 4, 10, 9), calendar: calendar),
                       .ask(last: last))
    }

    func testAStormSavedBeforeTheUpdateAsks() {
        XCTAssertEqual(StormDay.opening(last: last, startedAt: nil, now: StormFixtures.date(2026, 3, 10),
                                        calendar: calendar), .ask(last: last))
    }

    /// 03:30 and 05:30 UTC on March 10 are 11:30 PM on March 9 and 1:30 AM on
    /// March 10 in New York: two days there, one day in UTC.
    func testTheDayChangesInThePlayersTimeZone() {
        let evening = StormFixtures.date(2026, 3, 10, 3, 30)
        let afterMidnight = StormFixtures.date(2026, 3, 10, 5, 30)
        XCTAssertEqual(StormDay.opening(last: last, startedAt: evening, now: afterMidnight,
                                        calendar: calendar("America/New_York")), .ask(last: last))
        XCTAssertEqual(StormDay.opening(last: last, startedAt: evening, now: afterMidnight, calendar: calendar),
                       .again(last))
    }

    /// 23:30 and 00:30 UTC are the same day in Los Angeles.
    func testUTCMidnightIsNotANewDayElsewhere() {
        XCTAssertEqual(StormDay.opening(last: last, startedAt: StormFixtures.date(2026, 3, 10, 23, 30),
                                        now: StormFixtures.date(2026, 3, 11, 0, 30),
                                        calendar: calendar("America/Los_Angeles")), .again(last))
    }

    /// The 23-hour day: 12:30 AM to 11:30 PM on March 8, 2026 in New York.
    func testAShortDayIsStillOneDay() {
        let newYork = calendar("America/New_York")
        let start = newYork.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 0, minute: 30))!
        let end = newYork.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 23, minute: 30))!
        XCTAssertEqual(StormDay.opening(last: last, startedAt: start, now: end, calendar: newYork), .again(last))
    }

    // MARK: - Saving

    func testANewStormStartsNow() {
        let now = StormFixtures.date(2026, 3, 11, 8)
        XCTAssertEqual(StormDay.startedAt(saving: StormFixtures.script(), over: last,
                                          lastStartedAt: StormFixtures.date(2026, 3, 10), now: now), now)
        XCTAssertEqual(StormDay.startedAt(saving: last, over: nil, lastStartedAt: nil, now: now), now)
    }

    func testSpeakAgainAfterMidnightStaysYesterdaysStorm() {
        let started = StormFixtures.date(2026, 3, 10, 23, 58)
        let now = StormFixtures.date(2026, 3, 11, 0, 3)
        let kept = StormDay.startedAt(saving: last, over: last, lastStartedAt: started, now: now)
        XCTAssertEqual(kept, started)
        XCTAssertEqual(StormDay.opening(last: last, startedAt: kept, now: now, calendar: calendar), .ask(last: last))
    }

    // MARK: - The same storm on a new day

    func testClaudesStormIsWrittenAgainForSubscribers() {
        let claude = StormScript(name: "My son is sick", category: .health, language: .en, source: .claude,
                                 pairs: StormFixtures.validPairs(4))
        XCTAssertEqual(StormDay.followUp(to: claude, canUseClaude: true),
                       .claude(stormText: "My son is sick", fallback: .health))
        XCTAssertEqual(StormDay.followUp(to: claude, canUseClaude: false), .library(.health))
    }

    func testALibraryStormComesFromTheLibraryAgain() {
        XCTAssertEqual(StormDay.followUp(to: last, canUseClaude: true), .library(.fear))
    }
}
