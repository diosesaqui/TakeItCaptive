import XCTest
@testable import CaptiveCore

/// Who can play which storm, and the reviewed fallback library.
final class StormAllowanceAndLibraryTests: XCTestCase {

    private let calendar = StormFixtures.calendar

    // MARK: - Allowance

    func testSubscribersCanAlwaysPlayAndUseClaude() {
        let now = StormFixtures.date(2026, 3, 10, 12)
        XCTAssertTrue(StormAllowance.canPlay(isSubscribed: true, lastFreeStormDay: nil, now: now, calendar: calendar))
        XCTAssertTrue(StormAllowance.canPlay(isSubscribed: true, lastFreeStormDay: calendar.startOfDay(for: now),
                                             now: now, calendar: calendar))
        XCTAssertTrue(StormAllowance.canUseClaude(isSubscribed: true))
        XCTAssertFalse(StormAllowance.canUseClaude(isSubscribed: false))
    }

    func testFreePlayersGetOneStormPerCalendarDay() {
        let morning = StormFixtures.date(2026, 3, 10, 0, 1)
        let lateNight = StormFixtures.date(2026, 3, 10, 23, 59)
        let nextMorning = StormFixtures.date(2026, 3, 11, 0, 1)
        XCTAssertTrue(StormAllowance.canPlay(isSubscribed: false, lastFreeStormDay: nil, now: morning, calendar: calendar))

        var progress = StormProgress()
        StormAllowance.recordPlay(&progress, isSubscribed: false, now: morning, calendar: calendar)
        XCTAssertEqual(progress.lastFreeStormDay, StormFixtures.date(2026, 3, 10))
        XCTAssertFalse(StormAllowance.canPlay(isSubscribed: false, lastFreeStormDay: progress.lastFreeStormDay,
                                              now: lateNight, calendar: calendar))
        XCTAssertTrue(StormAllowance.canPlay(isSubscribed: false, lastFreeStormDay: progress.lastFreeStormDay,
                                             now: nextMorning, calendar: calendar))
    }

    func testRecordPlayMarksTheFirstStorm() {
        var free = StormProgress()
        XCTAssertFalse(free.hasPlayedStorm)
        StormAllowance.recordPlay(&free, isSubscribed: false, now: StormFixtures.date(2026, 3, 10, 15, 30),
                                  calendar: calendar)
        XCTAssertTrue(free.hasPlayedStorm)
        XCTAssertEqual(free.lastFreeStormDay, StormFixtures.date(2026, 3, 10))
    }

    func testRecordPlayDoesNotCountSubscribers() {
        var subscriber = StormProgress()
        StormAllowance.recordPlay(&subscriber, isSubscribed: true, now: StormFixtures.date(2026, 3, 10, 15),
                                  calendar: calendar)
        XCTAssertTrue(subscriber.hasPlayedStorm)
        XCTAssertNil(subscriber.lastFreeStormDay)
    }

    // MARK: - Library

    func testFixtureDecodes() throws {
        let library = try StormFixtures.library()
        XCTAssertEqual(library.storms.map(\.category), [.fear, .health])
        XCTAssertEqual(library.storm(.fear)?.pairs.count, 6)
        XCTAssertEqual(library.storm(.health)?.pairs.count, 6)
        XCTAssertNil(library.storm(.grief))
        let first = try XCTUnwrap(library.storm(.health)?.pairs.first)
        XCTAssertEqual(first.id, "health-01")
        XCTAssertEqual(first.reference, StormFixtures.ref("JER 30:17"))
        XCTAssertEqual(first.pair(.es).lie, "No te vas a mejorar.")
        XCTAssertEqual(first.pair(.en).id, "health-01")
        XCTAssertEqual(library.storm(.fear)?.pairs.first(where: { $0.id == "fear-05" })?.reference,
                       StormFixtures.ref("PHP 4:6-7"))
    }

    func testABadReferenceFailsToDecode() {
        let json = """
        {"version": 1, "storms": [{"category": "fear", "name": {"en": "Fear"}, "pairs": [
          {"id": "x", "reference": "Isaiah 41:10", "en": {"lie": "a b", "declaration": "c"},
           "es": {"lie": "a b", "declaration": "c"}}]}]}
        """
        XCTAssertThrowsError(try StormLibrary(data: Data(json.utf8)))
    }

    func testNames() throws {
        let library = try StormFixtures.library()
        XCTAssertEqual(library.name(of: .fear, language: .en), "Fear")
        XCTAssertEqual(library.name(of: .fear, language: .es), "Miedo")
        XCTAssertEqual(library.name(of: .health, language: .es), "Salud")
        XCTAssertEqual(library.name(of: .grief, language: .en), "Grief", "Missing storm: the raw value")

        let englishOnly = StormLibrary(storms: [
            StormLibrary.Storm(category: .finances, name: ["en": "Bills"], pairs: []),
            StormLibrary.Storm(category: .marriage, name: [:], pairs: []),
        ])
        XCTAssertEqual(englishOnly.name(of: .finances, language: .es), "Bills", "Falls back to English")
        XCTAssertEqual(englishOnly.name(of: .marriage, language: .es), "Marriage", "Then to the raw value")
    }

    func testScriptCountIsClampedToFourToSix() throws {
        let library = try StormFixtures.library()
        var generator = StormSeededGenerator(seed: 7)
        XCTAssertEqual(library.script(for: .fear, language: .en, count: 2, using: &generator)?.pairs.count, 4)
        XCTAssertEqual(library.script(for: .fear, language: .en, count: 5, using: &generator)?.pairs.count, 5)
        XCTAssertEqual(library.script(for: .fear, language: .en, count: 10, using: &generator)?.pairs.count, 6)
        XCTAssertEqual(library.script(for: .fear, language: .en)?.pairs.count, 5, "Default is 5")
    }

    func testScriptHasNoRepeatsAndCarriesTheLanguage() throws {
        let library = try StormFixtures.library()
        var generator = StormSeededGenerator(seed: 3)
        let script = try XCTUnwrap(library.script(for: .health, language: .es, count: 6, using: &generator))
        XCTAssertEqual(script.name, "Salud")
        XCTAssertEqual(script.category, .health)
        XCTAssertEqual(script.language, .es)
        XCTAssertEqual(script.source, .library)
        XCTAssertEqual(Set(script.pairs.compactMap(\.id)).count, 6)
        let entries = try XCTUnwrap(library.storm(.health)?.pairs)
        for pair in script.pairs {
            let entry = try XCTUnwrap(entries.first { $0.id == pair.id })
            XCTAssertEqual(pair, entry.pair(.es))
        }
    }

    func testScriptPrefersFreshPairs() throws {
        let library = try StormFixtures.library()
        let avoiding: Set<String> = ["fear-01", "fear-02", "fear-03", "fear-04"]
        for seed in UInt64(1)...20 {
            var generator = StormSeededGenerator(seed: seed)
            let script = try XCTUnwrap(library.script(for: .fear, language: .en, count: 4, avoiding: avoiding,
                                                      using: &generator))
            let ids = script.pairs.compactMap(\.id)
            XCTAssertEqual(ids.count, 4)
            XCTAssertEqual(Set(ids.prefix(2)), ["fear-05", "fear-06"], "Fresh pairs come first")
            XCTAssertTrue(Set(ids.suffix(2)).isSubset(of: avoiding), "Then recently played ones")
        }
    }

    func testScriptAvoidsRecentPairsWhenItCan() throws {
        let library = try StormFixtures.library()
        let avoiding: Set<String> = ["fear-01", "fear-02"]
        for seed in UInt64(1)...20 {
            var generator = StormSeededGenerator(seed: seed)
            let script = try XCTUnwrap(library.script(for: .fear, language: .en, count: 4, avoiding: avoiding,
                                                      using: &generator))
            XCTAssertTrue(Set(script.pairs.compactMap(\.id)).isDisjoint(with: avoiding))
        }
    }

    func testScriptIsNilWithoutEnoughPairs() throws {
        let library = try StormFixtures.library()
        XCTAssertNil(library.script(for: .grief, language: .en), "No such storm")
        let fear = try XCTUnwrap(library.storm(.fear))
        let thin = StormLibrary(storms: [
            StormLibrary.Storm(category: .fear, name: fear.name, pairs: Array(fear.pairs.prefix(3))),
        ])
        XCTAssertNil(thin.script(for: .fear, language: .en))
    }
}
