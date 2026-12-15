import XCTest
@testable import CaptiveCore

/// Morning ("Guard the gate") and evening ("Review the gate") check-ins.
final class CheckInTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(hour: Int, minute: Int = 0, day: Int = 15) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func testSlotRawValuesArePinned() {
        XCTAssertEqual(CheckInSlot.allCases.map(\.rawValue), ["morning", "evening"])
        XCTAssertEqual(CheckInPlanner.identifier(for: .morning), "checkin-morning")
        XCTAssertEqual(CheckInPlanner.identifier(for: .evening), "checkin-evening")
    }

    func testTimesFollowTheWakingWindow() {
        let settings = UserSettings(wakeHour: 7, sleepHour: 22)
        XCTAssertEqual(CheckInPlanner.minutes(for: .morning, settings: settings), 7 * 60)
        XCTAssertEqual(CheckInPlanner.minutes(for: .evening, settings: settings), 21 * 60 + 30)
    }

    func testMidnightSleepWrapsToTheEveningBefore() {
        let settings = UserSettings(wakeHour: 9, sleepHour: 0)
        XCTAssertEqual(CheckInPlanner.minutes(for: .evening, settings: settings), 23 * 60 + 30)
    }

    func testEveningKeepsTwoHoursFromTheMorning() {
        let settings = UserSettings(wakeHour: 20, sleepHour: 21)
        XCTAssertEqual(CheckInPlanner.minutes(for: .morning, settings: settings), 20 * 60)
        XCTAssertEqual(CheckInPlanner.minutes(for: .evening, settings: settings), 22 * 60)
    }

    func testCheckInsReplaceSpeakReminders() {
        XCTAssertTrue(CheckInPlanner.replacesSpeakReminders(UserSettings()))
        XCTAssertFalse(CheckInPlanner.replacesSpeakReminders(UserSettings(checkInsEnabled: false)))
    }

    func testSettingsSavedBeforeCheckInsDecodeWithThemOn() throws {
        // A settings blob from an earlier build: no checkInsEnabled key.
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(UserSettings())) as? [String: Any])
        old.removeValue(forKey: "checkInsEnabled")
        let data = try JSONSerialization.data(withJSONObject: old)
        let decoded = try JSONDecoder().decode(UserSettings.self, from: data)
        XCTAssertTrue(decoded.checkInsEnabled)

        let off = UserSettings(checkInsEnabled: false)
        XCTAssertFalse(try JSONDecoder().decode(UserSettings.self, from: JSONEncoder().encode(off)).checkInsEnabled)
    }

    func testSuggestedSlotByTimeOfDay() {
        XCTAssertEqual(CheckInPlanner.suggestedSlot(now: date(hour: 8), lastMorning: nil, lastEvening: nil,
                                                    calendar: calendar), .morning)
        XCTAssertNil(CheckInPlanner.suggestedSlot(now: date(hour: 14), lastMorning: nil, lastEvening: nil,
                                                  calendar: calendar))
        XCTAssertEqual(CheckInPlanner.suggestedSlot(now: date(hour: 20), lastMorning: nil, lastEvening: nil,
                                                    calendar: calendar), .evening)
    }

    func testDoneCheckInIsNotOfferedAgainThatDay() {
        XCTAssertNil(CheckInPlanner.suggestedSlot(now: date(hour: 9), lastMorning: date(hour: 7),
                                                  lastEvening: nil, calendar: calendar))
        // Yesterday's morning doesn't count for today.
        XCTAssertEqual(CheckInPlanner.suggestedSlot(now: date(hour: 9), lastMorning: date(hour: 7, day: 14),
                                                    lastEvening: nil, calendar: calendar), .morning)
        XCTAssertNil(CheckInPlanner.suggestedSlot(now: date(hour: 22), lastMorning: nil,
                                                  lastEvening: date(hour: 21), calendar: calendar))
    }

    func testSlotFromNotificationUserInfo() {
        XCTAssertEqual(CheckInPlanner.slot(userInfo: ["checkIn": "evening"]), .evening)
        XCTAssertNil(CheckInPlanner.slot(userInfo: ["checkIn": "noon"]))
        XCTAssertNil(CheckInPlanner.slot(userInfo: [:]))
    }

    func testCheckInEvents() {
        XCTAssertEqual(AnalyticsEvent.checkinStarted(slot: .morning).name, "checkin_started")
        XCTAssertEqual(AnalyticsEvent.checkinStarted(slot: .morning).properties, ["slot": "morning"])
        let done = AnalyticsEvent.checkinCompleted(slot: .evening, itemsAnswered: 3)
        XCTAssertEqual(done.name, "checkin_completed")
        XCTAssertEqual(done.properties, ["slot": "evening", "items_answered": "3"])
    }
}
