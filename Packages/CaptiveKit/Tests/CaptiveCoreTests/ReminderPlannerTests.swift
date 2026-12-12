import XCTest
import CaptiveCore

/// Fixtures for the reminder planner tests. Prefixed so they cannot collide
/// with helpers in other test files of this target.
private enum RPFixtures {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    /// Tuesday 10 March 2026, 13:17 UTC.
    static let now = date(2026, 3, 10, 13, 17)

    static func thought(createdAt: Date, overcome: Bool = false) -> ThoughtRecord {
        ThoughtRecord(text: "fixture", topic: .anxiety, pairID: "anxiety_001",
                      verseText: "Verse text", verseReference: "Philippians 4:6",
                      translation: "NIV", declaration: "Declaration",
                      createdAt: createdAt, isOvercome: overcome)
    }

    static func settings(perDay: Int = 5, hardestHour: Int = 21, wake: Int = 7, sleep: Int = 22,
                         enabled: Bool = true) -> UserSettings {
        UserSettings(hardestHour: hardestHour, remindersPerDay: perDay, wakeHour: wake,
                     sleepHour: sleep, remindersEnabled: enabled)
    }

    static func plan(_ thoughts: [ThoughtRecord], _ settings: UserSettings,
                     subscribed: Bool, now: Date = RPFixtures.now) -> [PlannedReminder] {
        ReminderPlanner.plan(thoughts: thoughts, settings: settings, isSubscribed: subscribed,
                             now: now, calendar: calendar)
    }

    static func hour(_ date: Date) -> Int { calendar.component(.hour, from: date) }
    static func minute(_ date: Date) -> Int { calendar.component(.minute, from: date) }
}

final class ReminderPlannerTests: XCTestCase {

    private let oldest = RPFixtures.thought(createdAt: RPFixtures.date(2026, 3, 1, 9))
    private let middle = RPFixtures.thought(createdAt: RPFixtures.date(2026, 3, 5, 9))
    private let newest = RPFixtures.thought(createdAt: RPFixtures.date(2026, 3, 9, 9))

    // MARK: - Cap

    func testSubscriberPlanStopsAtCapOfSixty() {
        let plan = RPFixtures.plan([oldest, middle, newest], RPFixtures.settings(perDay: 10), subscribed: true)
        XCTAssertEqual(plan.count, 60)
        XCTAssertEqual(ReminderPlanner.defaultCap, 60)
    }

    func testFreePlanAtThreeADayStillReachesCap() {
        // 60 reminders at 3 a day need about 20 days; the rolling window keeps going.
        let plan = RPFixtures.plan([oldest], RPFixtures.settings(perDay: 3), subscribed: false)
        XCTAssertEqual(plan.count, 60)
    }

    func testCustomCapIsHonored() {
        let plan = ReminderPlanner.plan(thoughts: [oldest], settings: RPFixtures.settings(),
                                        isSubscribed: true, now: RPFixtures.now,
                                        calendar: RPFixtures.calendar, cap: 7)
        XCTAssertEqual(plan.count, 7)
    }

    // MARK: - Free vs subscriber

    func testFreeUserGetsRemindersOnlyForFirstActiveThought() {
        let plan = RPFixtures.plan([newest, oldest, middle], RPFixtures.settings(), subscribed: false)
        XCTAssertFalse(plan.isEmpty)
        XCTAssertEqual(Set(plan.map(\.thoughtID)), [oldest.id])
    }

    func testFreeUserMovesToNextThoughtWhenFirstIsOvercome() {
        var overcomeOldest = oldest
        overcomeOldest.isOvercome = true
        let plan = RPFixtures.plan([newest, overcomeOldest, middle], RPFixtures.settings(), subscribed: false)
        XCTAssertEqual(Set(plan.map(\.thoughtID)), [middle.id])
    }

    func testSubscriberGetsRemindersForEveryActiveThought() {
        let plan = RPFixtures.plan([newest, oldest, middle], RPFixtures.settings(), subscribed: true)
        XCTAssertEqual(Set(plan.map(\.thoughtID)), [oldest.id, middle.id, newest.id])
    }

    func testSubscriberRotationSpreadsSlotsEvenly() {
        let plan = RPFixtures.plan([oldest, middle, newest], RPFixtures.settings(perDay: 6), subscribed: true)
        let counts = Dictionary(grouping: plan, by: \.thoughtID).mapValues(\.count)
        XCTAssertEqual(counts.count, 3)
        XCTAssertLessThanOrEqual(counts.values.max()! - counts.values.min()!, 1)
    }

    // MARK: - Overcome and disabled

    func testOvercomeThoughtsGetNoReminders() {
        let overcome = RPFixtures.thought(createdAt: RPFixtures.date(2026, 3, 2), overcome: true)
        let plan = RPFixtures.plan([overcome, middle, newest], RPFixtures.settings(), subscribed: true)
        XCTAssertFalse(plan.contains { $0.thoughtID == overcome.id })
        XCTAssertEqual(Set(plan.map(\.thoughtID)), [middle.id, newest.id])
    }

    func testAllThoughtsOvercomeMeansNoReminders() {
        let a = RPFixtures.thought(createdAt: RPFixtures.date(2026, 3, 2), overcome: true)
        let b = RPFixtures.thought(createdAt: RPFixtures.date(2026, 3, 3), overcome: true)
        XCTAssertTrue(RPFixtures.plan([a, b], RPFixtures.settings(), subscribed: true).isEmpty)
    }

    func testNoThoughtsMeansNoReminders() {
        XCTAssertTrue(RPFixtures.plan([], RPFixtures.settings(), subscribed: true).isEmpty)
    }

    func testDisabledRemindersMeansNoReminders() {
        let plan = RPFixtures.plan([oldest, middle], RPFixtures.settings(enabled: false), subscribed: true)
        XCTAssertTrue(plan.isEmpty)
    }

    // MARK: - Times

    func testFireDatesAreInTheFutureAndInsideWakingWindow() {
        let settings = RPFixtures.settings(perDay: 10, hardestHour: 21, wake: 7, sleep: 22)
        let plan = RPFixtures.plan([oldest, middle], settings, subscribed: true)
        XCTAssertFalse(plan.isEmpty)
        for reminder in plan {
            XCTAssertGreaterThan(reminder.fireDate, RPFixtures.now)
            let hour = RPFixtures.hour(reminder.fireDate)
            XCTAssertTrue((7..<22).contains(hour), "fires at hour \(hour)")
        }
    }

    func testFireDatesAreSortedAndUnique() {
        let plan = RPFixtures.plan([oldest, middle, newest], RPFixtures.settings(perDay: 7), subscribed: true)
        XCTAssertEqual(plan.map(\.fireDate), plan.map(\.fireDate).sorted())
        XCTAssertEqual(Set(plan.map(\.fireDate)).count, plan.count)
    }

    func testWindowThatCrossesMidnightStaysInsideWindow() {
        let settings = RPFixtures.settings(perDay: 4, hardestHour: 23, wake: 18, sleep: 2)
        let plan = RPFixtures.plan([oldest], settings, subscribed: false)
        XCTAssertEqual(plan.count, 60)
        let allowed: Set<Int> = [18, 19, 20, 21, 22, 23, 0, 1]
        for reminder in plan {
            XCTAssertGreaterThan(reminder.fireDate, RPFixtures.now)
            XCTAssertTrue(allowed.contains(RPFixtures.hour(reminder.fireDate)))
        }
    }

    func testCountPerDayMatchesSetting() {
        for perDay in UserSettings.remindersPerDayRange {
            let plan = RPFixtures.plan([oldest], RPFixtures.settings(perDay: perDay), subscribed: false)
            let byDay = Dictionary(grouping: plan) { RPFixtures.calendar.startOfDay(for: $0.fireDate) }
            let days = byDay.keys.sorted()
            XCTAssertGreaterThanOrEqual(days.count, 3, "perDay \(perDay)")
            for day in days {
                XCTAssertLessThanOrEqual(byDay[day]!.count, perDay, "perDay \(perDay)")
            }
            // Every day but the partial first day and the capped last day is full.
            for day in days.dropFirst().dropLast() {
                XCTAssertEqual(byDay[day]!.count, perDay, "perDay \(perDay)")
            }
        }
    }

    func testRemindersPerDayOutsideRangeIsClamped() {
        var settings = RPFixtures.settings()
        settings.remindersPerDay = 25
        XCTAssertEqual(ReminderPlanner.dailySlotMinutes(for: settings).count, 10)
        settings.remindersPerDay = 0
        XCTAssertEqual(ReminderPlanner.dailySlotMinutes(for: settings).count, 3)
    }

    func testOneSlotLandsExactlyOnHardestHour() {
        let settings = RPFixtures.settings(perDay: 5, hardestHour: 13, wake: 7, sleep: 22)
        let slots = ReminderPlanner.dailySlotMinutes(for: settings)
        XCTAssertEqual(slots.count, 5)
        XCTAssertTrue(slots.contains(13 * 60))

        // And the plan has it on a full day.
        let plan = RPFixtures.plan([oldest], settings, subscribed: false)
        let tomorrow = RPFixtures.date(2026, 3, 11)
        XCTAssertTrue(plan.contains { reminder in
            RPFixtures.calendar.isDate(reminder.fireDate, inSameDayAs: tomorrow)
                && RPFixtures.hour(reminder.fireDate) == 13
                && RPFixtures.minute(reminder.fireDate) == 0
        })
    }

    func testRestOfSlotsStaySpreadAcrossTheDay() {
        let settings = RPFixtures.settings(perDay: 5, hardestHour: 21, wake: 7, sleep: 22)
        let slots = ReminderPlanner.dailySlotMinutes(for: settings)
        XCTAssertEqual(slots, [8 * 60 + 30, 11 * 60 + 30, 14 * 60 + 30, 17 * 60 + 30, 21 * 60])
    }

    func testHardestHourOutsideWindowIsPulledInside() {
        let lateSettings = RPFixtures.settings(perDay: 5, hardestHour: 23, wake: 7, sleep: 22)
        let late = ReminderPlanner.dailySlotMinutes(for: lateSettings)
        XCTAssertTrue(late.allSatisfy { (7 * 60)..<(22 * 60) ~= $0 })
        XCTAssertTrue(late.contains(21 * 60 + 30))

        let earlySettings = RPFixtures.settings(perDay: 5, hardestHour: 5, wake: 7, sleep: 22)
        let early = ReminderPlanner.dailySlotMinutes(for: earlySettings)
        XCTAssertTrue(early.contains(7 * 60))
    }

    // MARK: - Identifiers

    func testIdentifiersArePrefixedUniqueAndDeterministic() {
        let first = RPFixtures.plan([oldest, middle], RPFixtures.settings(), subscribed: true)
        let second = RPFixtures.plan([oldest, middle], RPFixtures.settings(), subscribed: true)
        XCTAssertEqual(first, second)
        XCTAssertEqual(Set(first.map(\.identifier)).count, first.count)
        for reminder in first {
            XCTAssertTrue(reminder.identifier.hasPrefix(ReminderPlanner.identifierPrefix))
            XCTAssertTrue(reminder.identifier.contains(reminder.thoughtID.uuidString))
            XCTAssertEqual(reminder.identifier,
                           ReminderPlanner.identifier(thoughtID: reminder.thoughtID, fireDate: reminder.fireDate))
        }
    }

    func testReplanningLaterKeepsThoughtAssignedToSameTime() {
        let settings = RPFixtures.settings(perDay: 5)
        let earlier = RPFixtures.plan([oldest, middle, newest], settings, subscribed: true)
        let later = RPFixtures.plan([oldest, middle, newest], settings, subscribed: true,
                                    now: RPFixtures.date(2026, 3, 11, 10, 0))
        let earlierByDate = Dictionary(uniqueKeysWithValues: earlier.map { ($0.fireDate, $0.thoughtID) })
        var overlaps = 0
        for reminder in later {
            if let thoughtID = earlierByDate[reminder.fireDate] {
                XCTAssertEqual(thoughtID, reminder.thoughtID)
                overlaps += 1
            }
        }
        XCTAssertGreaterThan(overlaps, 0)
    }
}
