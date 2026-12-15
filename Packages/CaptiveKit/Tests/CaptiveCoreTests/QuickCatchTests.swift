import XCTest
@testable import CaptiveCore

/// Quick Catch: catch a thought in seconds, answer it later. Catching is free
/// and always passes the crisis check first.
final class QuickCatchTests: XCTestCase {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testEntryRawValuesArePinned() {
        XCTAssertEqual(CatchEntry.allCases.map(\.rawValue), ["app", "widget", "control", "shortcut", "checkin"])
    }

    func testCatchTrimsAndStores() {
        var inbox = QuickCatchInbox()
        let result = QuickCatcher.catchThought("  I'm going to fail \n", entry: .widget,
                                               safety: FixedSafety(verdict: .clear), inbox: &inbox, now: now)
        guard case .caught(let item) = result else { return XCTFail("Expected a catch, got \(result)") }
        XCTAssertEqual(item.text, "I'm going to fail")
        XCTAssertEqual(item.entry, .widget)
        XCTAssertEqual(item.caughtAt, now)
        XCTAssertFalse(item.reported)
        XCTAssertEqual(inbox.items, [item])
    }

    func testCrisisIsNeverStored() {
        var inbox = QuickCatchInbox()
        let result = QuickCatcher.catchThought("anything", entry: .shortcut,
                                               safety: FixedSafety(verdict: .crisis), inbox: &inbox, now: now)
        XCTAssertEqual(result, .crisis)
        XCTAssertTrue(inbox.isEmpty)
    }

    func testRealSafetyServiceBlocksACrisisCatch() {
        var inbox = QuickCatchInbox()
        let result = QuickCatcher.catchThought("I want to kill myself", entry: .shortcut,
                                               safety: SafetyService(), inbox: &inbox, now: now)
        XCTAssertEqual(result, .crisis)
        XCTAssertTrue(inbox.isEmpty)
    }

    func testEmptyCatchIsIgnored() {
        var inbox = QuickCatchInbox()
        XCTAssertEqual(QuickCatcher.catchThought("   ", entry: .app, safety: FixedSafety(verdict: .clear),
                                                 inbox: &inbox, now: now), .empty)
        XCTAssertNil(inbox.add("\n", entry: .app, at: now))
        XCTAssertTrue(inbox.isEmpty)
    }

    func testLongThoughtIsCut() {
        var inbox = QuickCatchInbox()
        let long = String(repeating: "a", count: QuickCatchInbox.maxTextLength + 50)
        let item = inbox.add(long, entry: .app, at: now)
        XCTAssertEqual(item?.text.count, QuickCatchInbox.maxTextLength)
    }

    func testCapacityDropsTheOldest() {
        var inbox = QuickCatchInbox()
        for index in 0..<(QuickCatchInbox.capacity + 3) {
            inbox.add("thought \(index)", entry: .app, at: now.addingTimeInterval(Double(index)))
        }
        XCTAssertEqual(inbox.count, QuickCatchInbox.capacity)
        XCTAssertEqual(inbox.items.first?.text, "thought 3")
        XCTAssertEqual(inbox.pending.first?.text, "thought \(QuickCatchInbox.capacity + 2)", "newest first")
    }

    func testRemove() throws {
        var inbox = QuickCatchInbox()
        let a = try XCTUnwrap(inbox.add("a", entry: .app, at: now))
        let b = try XCTUnwrap(inbox.add("b", entry: .app, at: now.addingTimeInterval(1)))
        inbox.remove(id: a.id)
        XCTAssertEqual(inbox.items, [b])
    }

    func testCaughtTodayUsesTheCalendarDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let startOfDay = calendar.startOfDay(for: now)
        var inbox = QuickCatchInbox()
        inbox.add("yesterday", entry: .app, at: startOfDay.addingTimeInterval(-60))
        inbox.add("this morning", entry: .widget, at: startOfDay.addingTimeInterval(60))
        inbox.add("just now", entry: .shortcut, at: now)
        XCTAssertEqual(inbox.caughtToday(now: now, calendar: calendar).map(\.text), ["just now", "this morning"])
    }

    func testTakeUnreportedOnlyOnce() {
        var inbox = QuickCatchInbox()
        inbox.add("from the shortcut", entry: .shortcut, at: now)
        inbox.add("in the app", entry: .app, at: now, reported: true)
        XCTAssertEqual(inbox.takeUnreported().map(\.entry), [.shortcut])
        XCTAssertEqual(inbox.takeUnreported(), [])
        XCTAssertTrue(inbox.items.allSatisfy(\.reported))
    }

    func testInboxRoundTripsThroughJSON() throws {
        var inbox = QuickCatchInbox()
        inbox.add("one", entry: .control, at: now)
        let data = try JSONEncoder().encode(inbox)
        XCTAssertEqual(try JSONDecoder().decode(QuickCatchInbox.self, from: data), inbox)
    }

    func testCatchLinks() {
        XCTAssertEqual(QuickCatchLink.entry(for: QuickCatchLink.widgetURL), .widget)
        XCTAssertEqual(QuickCatchLink.entry(for: QuickCatchLink.controlURL), .control)
        XCTAssertEqual(QuickCatchLink.entry(for: URL(string: "takeitcaptive://catch")!), .app)
        XCTAssertNil(QuickCatchLink.entry(for: URL(string: "takeitcaptive://storm?from=widget")!))
        XCTAssertNil(QuickCatchLink.entry(for: URL(string: "https://catch.example?from=widget")!))
    }

    func testCaughtEventCarriesOnlyTheEntry() {
        let event = AnalyticsEvent.thoughtCaught(entry: .widget)
        XCTAssertEqual(event.name, "thought_caught")
        XCTAssertEqual(event.properties, ["entry": "widget"])
    }
}
