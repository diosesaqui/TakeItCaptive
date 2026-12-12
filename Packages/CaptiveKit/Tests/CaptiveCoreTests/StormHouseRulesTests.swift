import XCTest
@testable import CaptiveCore

/// The storm house rules checked on everything Claude writes: declarations
/// first person, present, 10 to 18 words, authority not begging, no dashes;
/// short lies; pairs with a verse in the bundled Bible, no repeats, at most 6.
final class StormHouseRulesTests: XCTestCase {

    private func declaration(_ text: String, _ language: AppLanguage = .en) -> Bool {
        StormHouseRules.followsDeclarationRules(text, language: language)
    }

    // MARK: - Declarations

    func testValidEnglishDeclarations() {
        XCTAssertTrue(declaration("Fear, you have no place in my house, because my God is with me."))
        XCTAssertTrue(declaration("God keeps my mind in perfect peace, because I trust in Him today."))
        XCTAssertTrue(declaration("By the wounds of Jesus I am healed, and His life fills my body."))
    }

    func testValidSpanishDeclarations() {
        XCTAssertTrue(declaration("Miedo, no tienes lugar en mi casa, porque mi Dios está conmigo.", .es))
        XCTAssertTrue(declaration("Por las heridas de Jesús soy sano, y su vida llena mi cuerpo.", .es))
        // "siempre" ends in "re" without an accent: not a future tense.
        XCTAssertTrue(declaration("Mi Dios está conmigo siempre y su paz guarda mi corazón hoy.", .es))
    }

    func testIWillIsRejected() {
        XCTAssertFalse(declaration("I will walk in peace today because the Lord my God is with me."))
        XCTAssertFalse(declaration("I'll walk in peace today because the Lord my God is with me."))
        XCTAssertFalse(declaration("I am going to walk in peace because the Lord my God is with me."))
    }

    func testBeggingIsRejected() {
        XCTAssertFalse(declaration("Please God, take this fear away from me and give me your peace."))
        XCTAssertFalse(declaration("I pray that God takes this storm away and gives me His peace."))
        XCTAssertFalse(declaration("God, help me stand in this storm and give my heart your peace."))
        XCTAssertFalse(declaration("Maybe my God is with me and His peace guards my heart today."))
    }

    func testDashesAreRejected() {
        XCTAssertFalse(declaration("I am held by God \u{2014} nothing can pull me out of His hand."))
        XCTAssertFalse(declaration("I am held by God \u{2013} nothing can pull me out of His hand."))
        XCTAssertFalse(declaration("I am held by God - nothing can pull me out of His hand."))
        XCTAssertFalse(declaration("I am held by God -- nothing can pull me out of His hand."))
    }

    func testWordCountBounds() {
        XCTAssertFalse(declaration("I am loved by God and I am free."), "9 words")
        XCTAssertTrue(declaration("I am loved by God and I am free today."), "10 words")
        XCTAssertTrue(declaration("I am loved by God and I am free today in every part of my life and home."),
                      "18 words")
        XCTAssertFalse(declaration("I am loved by God and I am free today in every part of my life and home now."),
                       "19 words")
        XCTAssertFalse(declaration(""))
        XCTAssertFalse(declaration("   "))
    }

    func testFirstPersonIsRequired() {
        XCTAssertFalse(declaration("God is good and His mercy endures forever over every single day."))
        XCTAssertFalse(declaration("Dios es bueno y su misericordia permanece para siempre sobre cada día.", .es))
    }

    func testSpanishFutureIsRejected() {
        XCTAssertFalse(declaration("Seré fuerte y valiente porque el Señor mi Dios va conmigo siempre.", .es))
        XCTAssertFalse(declaration("Venceré esta tormenta porque el Señor mi Dios va conmigo siempre.", .es))
        XCTAssertFalse(declaration("Voy a caminar en paz porque mi Dios está conmigo hoy y siempre.", .es))
    }

    func testSpanishBeggingIsRejected() {
        XCTAssertFalse(declaration("Por favor Señor, quita este miedo de mi corazón y dame tu paz.", .es))
        XCTAssertFalse(declaration("Te pido, Señor, que quites este miedo de mi corazón y me des paz.", .es))
    }

    func testRulesAreCheckedInTheStormsLanguage() {
        // An English declaration read as Spanish has no Spanish first person.
        XCTAssertFalse(declaration("God keeps my mind in perfect peace, because I trust in Him today.", .es))
    }

    // MARK: - Lies

    func testLies() {
        XCTAssertTrue(StormHouseRules.followsLieRules("You'll never get out of this."))
        XCTAssertTrue(StormHouseRules.followsLieRules("Nunca vas a salir de esto."))
        XCTAssertTrue(StormHouseRules.followsLieRules("Give up."), "2 words")
        XCTAssertFalse(StormHouseRules.followsLieRules("Never."), "1 word")
        XCTAssertFalse(StormHouseRules.followsLieRules(""))
        XCTAssertTrue(StormHouseRules.followsLieRules("You will never get out of this and no one is coming to help."),
                      "14 words")
        XCTAssertFalse(StormHouseRules.followsLieRules(
            "You will never get out of this and no one is coming to help you."), "15 words")
    }

    func testLiesTooLongInCharactersAreRejected() {
        let long = "Everything you ever built is crumbling apart, and absolutely nothing whatsoever can stop it."
        XCTAssertGreaterThan(long.count, StormHouseRules.maxLieCharacters)
        XCTAssertLessThanOrEqual(HouseRules.rawWords(long).count, 14)
        XCTAssertFalse(StormHouseRules.followsLieRules(long))
    }

    // MARK: - Valid pairs

    func testValidPairsDropsBrokenPairsAndKeepsOrder() {
        var pairs = StormFixtures.validPairs(4)
        pairs.insert(StormFixtures.beggingPair(), at: 1)
        pairs.append(StormPair(lie: "Never.", reference: StormFixtures.ref("PSA 23:4"),
                               declaration: "I am held by God and His peace guards my heart forever."))
        let valid = StormHouseRules.validPairs(pairs, language: .en, verses: FakeVerses())
        XCTAssertEqual(valid, StormFixtures.validPairs(4))
    }

    func testValidPairsDropsVersesTheBibleDoesNotHave() {
        var pairs = StormFixtures.validPairs(3)
        pairs.append(StormPair(lie: "It is too late for you.", reference: StormFixtures.ref("PSA 23:4"),
                               declaration: "The Lord is my shepherd, and I lack nothing I need today."))
        let verses = FakeVerses(missing: ["PSA 23:4"])
        let valid = StormHouseRules.validPairs(pairs, language: .en, verses: verses)
        XCTAssertEqual(valid, StormFixtures.validPairs(3))
        XCTAssertEqual(StormHouseRules.validPairs(pairs, language: .en, verses: FakeVerses()).count, 4)
    }

    func testValidPairsDropsRepeatedDeclarations() {
        let first = StormFixtures.validPairs(1)[0]
        let repeated = StormPair(lie: "You are on your own now.", reference: StormFixtures.ref("ISA 41:10"),
                                 declaration: "i am HELD by God, and His peace guards my heart today!")
        let valid = StormHouseRules.validPairs([first, repeated] + StormFixtures.validPairs(3).dropFirst(),
                                               language: .en, verses: FakeVerses())
        XCTAssertEqual(valid.count, 3)
        XCTAssertEqual(valid.first, first)
    }

    func testValidPairsAreCappedAtSix() {
        let pairs = StormFixtures.validPairs(8)
        let valid = StormHouseRules.validPairs(pairs, language: .en, verses: FakeVerses())
        XCTAssertEqual(valid, Array(pairs.prefix(6)))
    }

    // MARK: - Shipped content

    func testFixtureLibraryFollowsTheRules() throws {
        let library = try StormFixtures.library()
        for storm in library.storms {
            for entry in storm.pairs {
                for language in AppLanguage.allCases {
                    let pair = entry.pair(language)
                    XCTAssertTrue(StormHouseRules.followsLieRules(pair.lie), "\(entry.id) \(language) lie")
                    XCTAssertTrue(StormHouseRules.followsDeclarationRules(pair.declaration, language: language),
                                  "\(entry.id) \(language) declaration")
                }
            }
        }
    }

    func testBuiltInStormFollowsTheRules() {
        for language in AppLanguage.allCases {
            let storm = StormEngine.builtInStorm(language)
            XCTAssertEqual(StormHouseRules.validPairs(storm.pairs, language: language, verses: FakeVerses()),
                           storm.pairs, "\(language)")
        }
    }
}
