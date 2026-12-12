import XCTest
@testable import CaptiveCore

/// The sky, the comeback, the three storm notifications and the widget
/// timeline, all from `lastSpokenAt`.
final class StormSkyTests: XCTestCase {

    private let hour = StormFixtures.hour
    /// Tuesday 10 March 2026, 09:00 UTC.
    private let win = StormFixtures.date(2026, 3, 10, 9)

    private func state(after hours: TimeInterval) -> SkyState {
        StormSky.state(lastSpokenAt: win, now: win.addingTimeInterval(hours * hour))
    }

    // MARK: - State

    func testNeverPlayedIsTheFirstStorm() {
        XCTAssertEqual(StormSky.state(lastSpokenAt: nil, now: win), .firstStorm)
        XCTAssertEqual(SkyState.firstStorm.stage, .gathering)
    }

    func testClearForTheFirstDay() {
        let until = win.addingTimeInterval(24 * hour)
        XCTAssertEqual(state(after: 0), .clear(until: until))
        XCTAssertEqual(state(after: 23 + 59.0 / 60.0), .clear(until: until))
        XCTAssertEqual(state(after: 0).stage, .breaking)
    }

    func testGatheringFromTwentyFourHours() {
        XCTAssertEqual(state(after: 24), .gathering)
        XCTAssertEqual(state(after: 47), .gathering)
        XCTAssertEqual(state(after: 24).stage, .gathering)
    }

    func testBuildingFromFortyEightHours() {
        XCTAssertEqual(state(after: 48), .building)
        XCTAssertEqual(state(after: 95), .building)
        XCTAssertEqual(state(after: 48).stage, .building)
    }

    func testRagingFromFourDays() {
        XCTAssertEqual(state(after: 96), .raging)
        XCTAssertEqual(state(after: 24 * 10), .raging)
        XCTAssertEqual(state(after: 96).stage, .raging)
    }

    func testStateNames() {
        XCTAssertEqual(state(after: 1).name, "clear")
        XCTAssertEqual(SkyState.firstStorm.name, "first_storm")
        XCTAssertEqual(SkyState.raging.name, "raging")
    }

    // MARK: - Clear hours left

    func testClearHoursLeftRoundsUp() {
        XCTAssertEqual(StormSky.clearHoursLeft(lastSpokenAt: win, now: win), 24)
        XCTAssertEqual(StormSky.clearHoursLeft(lastSpokenAt: win, now: win.addingTimeInterval(10.5 * hour)), 14)
        XCTAssertEqual(StormSky.clearHoursLeft(lastSpokenAt: win, now: win.addingTimeInterval(23 * hour + 59 * 60)), 1)
    }

    func testClearHoursLeftIsNilWhenNotClear() {
        XCTAssertNil(StormSky.clearHoursLeft(lastSpokenAt: win, now: win.addingTimeInterval(24 * hour)))
        XCTAssertNil(StormSky.clearHoursLeft(lastSpokenAt: nil, now: win))
    }

    // MARK: - Comeback

    func testComebackAfterTwoDays() {
        XCTAssertFalse(StormSky.isComeback(lastSpokenAt: nil, now: win))
        XCTAssertFalse(StormSky.isComeback(lastSpokenAt: win, now: win.addingTimeInterval(47 * hour)))
        XCTAssertTrue(StormSky.isComeback(lastSpokenAt: win, now: win.addingTimeInterval(48 * hour)))
        XCTAssertTrue(StormSky.isComeback(lastSpokenAt: win, now: win.addingTimeInterval(240 * hour)))
    }

    // MARK: - Notifications

    private func plan(win: Date, hour: Int, now: Date? = nil) -> [StormSky.PlannedReturn] {
        StormSky.notificationPlan(lastSpokenAt: win, hour: hour, now: now ?? win, calendar: StormFixtures.calendar)
    }

    func testThreeNotificationsAtTheChosenHourOnEachThresholdDay() {
        let planned = plan(win: win, hour: 21)
        XCTAssertEqual(planned.map(\.kind), [.gathering, .building, .raging])
        XCTAssertEqual(planned.map(\.fireDate), [
            StormFixtures.date(2026, 3, 11, 21),
            StormFixtures.date(2026, 3, 12, 21),
            StormFixtures.date(2026, 3, 14, 21),
        ])
        XCTAssertEqual(planned.map(\.identifier),
                       ["storm-return-gathering", "storm-return-building", "storm-return-raging"])
    }

    func testLateWinWaitsForTheNextDayAtTheChosenHour() {
        // Won at 22:30: each threshold passes at 22:30, after 21:00, so each
        // notification is the following day at 21:00.
        let late = StormFixtures.date(2026, 3, 10, 22, 30)
        XCTAssertEqual(plan(win: late, hour: 21).map(\.fireDate), [
            StormFixtures.date(2026, 3, 12, 21),
            StormFixtures.date(2026, 3, 13, 21),
            StormFixtures.date(2026, 3, 15, 21),
        ])
    }

    func testWinExactlyAtTheChosenHourFiresOnTheThreshold() {
        let onTheHour = StormFixtures.date(2026, 3, 10, 21)
        XCTAssertEqual(plan(win: onTheHour, hour: 21).map(\.fireDate), [
            StormFixtures.date(2026, 3, 11, 21),
            StormFixtures.date(2026, 3, 12, 21),
            StormFixtures.date(2026, 3, 14, 21),
        ])
    }

    func testNeverFiresBeforeTheSkyChanges() {
        for planned in plan(win: StormFixtures.date(2026, 3, 10, 22, 30), hour: 21) {
            let offset: TimeInterval
            switch planned.kind {
            case .gathering: offset = StormSky.gatheringAfter
            case .building: offset = StormSky.buildingAfter
            case .raging: offset = StormSky.ragingAfter
            }
            XCTAssertGreaterThanOrEqual(planned.fireDate, StormFixtures.date(2026, 3, 10, 22, 30).addingTimeInterval(offset))
        }
    }

    func testPastDatesAreLeftOut() {
        // 50 hours after a 09:00 win: the gathering notice (day 1, 21:00) has passed.
        let planned = plan(win: win, hour: 21, now: win.addingTimeInterval(50 * hour))
        XCTAssertEqual(planned.map(\.kind), [.building, .raging])
        XCTAssertTrue(planned.allSatisfy { $0.fireDate > win.addingTimeInterval(50 * hour) })
        XCTAssertTrue(plan(win: win, hour: 21, now: win.addingTimeInterval(240 * hour)).isEmpty,
                      "Nothing after day 4")
    }

    func testHourIsClamped() {
        XCTAssertEqual(plan(win: win, hour: 30).map(\.fireDate), [
            StormFixtures.date(2026, 3, 11, 23),
            StormFixtures.date(2026, 3, 12, 23),
            StormFixtures.date(2026, 3, 14, 23),
        ])
        XCTAssertEqual(plan(win: win, hour: -5).map(\.fireDate), [
            StormFixtures.date(2026, 3, 12, 0),
            StormFixtures.date(2026, 3, 13, 0),
            StormFixtures.date(2026, 3, 15, 0),
        ])
    }

    // MARK: - Widget timeline

    private func assertSortedUnique(_ dates: [Date], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(dates, dates.sorted(), "Not sorted", file: file, line: line)
        XCTAssertEqual(Set(dates).count, dates.count, "Has duplicates", file: file, line: line)
    }

    func testTimelineWithNoWinIsJustNow() {
        XCTAssertEqual(StormSky.timelineDates(lastSpokenAt: nil, now: win), [win])
    }

    func testTimelineRightAfterAWin() {
        let dates = StormSky.timelineDates(lastSpokenAt: win, now: win)
        assertSortedUnique(dates)
        // Now, 23 hourly redraws while clear, then the three thresholds.
        XCTAssertEqual(dates.count, 27)
        XCTAssertEqual(dates.first, win)
        XCTAssertEqual(dates[1], win.addingTimeInterval(hour))
        XCTAssertEqual(dates[23], win.addingTimeInterval(23 * hour))
        XCTAssertEqual(Array(dates.suffix(3)), [
            win.addingTimeInterval(24 * hour), win.addingTimeInterval(48 * hour), win.addingTimeInterval(96 * hour),
        ])
    }

    func testTimelineLateInTheClearDay() {
        let now = win.addingTimeInterval(20.5 * hour) // 3.5 hours of clear sky left
        let dates = StormSky.timelineDates(lastSpokenAt: win, now: now)
        assertSortedUnique(dates)
        XCTAssertEqual(dates, [
            now, now.addingTimeInterval(hour), now.addingTimeInterval(2 * hour), now.addingTimeInterval(3 * hour),
            win.addingTimeInterval(24 * hour), win.addingTimeInterval(48 * hour), win.addingTimeInterval(96 * hour),
        ])
    }

    func testTimelineAfterTheSkyTurns() {
        let now = win.addingTimeInterval(50 * hour)
        let dates = StormSky.timelineDates(lastSpokenAt: win, now: now)
        assertSortedUnique(dates)
        XCTAssertEqual(dates, [now, win.addingTimeInterval(96 * hour)])
        XCTAssertEqual(StormSky.timelineDates(lastSpokenAt: win, now: win.addingTimeInterval(100 * hour)),
                       [win.addingTimeInterval(100 * hour)])
    }
}
