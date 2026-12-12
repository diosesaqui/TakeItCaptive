import XCTest
@testable import CaptiveCore

/// The pieces under the engine: SpeakLife's house rules per language, USFM
/// references, the language helper, the library loader and the on-device
/// terrain classifier.
final class HouseRulesAndLibraryTests: XCTestCase {

    // MARK: - Declarations (Beat it)

    func testEnglishDeclarationRules() {
        let pass = [
            "I walk into that room with the calm of Christ, and I am ready.",
            // "hope" as the object of confidence is fine (Hebrews 11:1).
            "I have certainty about what I hope for, because God keeps His word.",
        ]
        for line in pass {
            XCTAssertTrue(HouseRules.followsHouseRules(line, language: .en), line)
        }
        let fail = [
            "I am at peace.",                                                              // too short
            "I am at peace \u{2014} Christ holds my mind and my heart right now today.",     // dash
            "God holds every part of this day in His strong and faithful hands.",          // not first person
            "I will stand firm in this storm because Christ is with me always.",           // future
            "Maybe I can find some rest in Christ tonight if I try hard enough.",          // hedging
            "I am not afraid, because Christ is with me in this room today.",              // names the low thing
            "I am held by Christ and His love covers every part of my life, my home, my work and my family today.", // too long
        ]
        for line in fail {
            XCTAssertFalse(HouseRules.followsHouseRules(line, language: .en), line)
        }
    }

    func testDeclarationMayNotRepeatWhatTheRebukeNamed() {
        let line = "My mortgage is covered and my house stands on God's faithful provision today."
        XCTAssertTrue(HouseRules.followsHouseRules(line, language: .en))
        XCTAssertFalse(HouseRules.followsHouseRules(line, rebuke: "Mortgage, you do not rule my house.", language: .en))
    }

    func testSpanishDeclarationRules() {
        let pass = [
            "Entro a esa sala con la calma de Cristo, y estoy listo.",
            // First person without "yo": the verb carries it.
            "Soy hijo amado de Dios, y descanso en su paz todo este día.",
            // "Padre" and "siempre" end in "re" but are not future tense.
            "Mi Padre me cuida siempre, y descanso en su amor cada día.",
        ]
        for line in pass {
            XCTAssertTrue(HouseRules.followsHouseRules(line, language: .es), line)
        }
        let fail = [
            "Dios sostiene cada parte de este día en sus manos fuertes y fieles.",  // not first person
            "Venceré esta batalla porque Cristo camina conmigo cada día de mi vida.", // future
            "Voy a caminar en paz porque Cristo está conmigo en este lugar.",       // future
            "No tengo miedo, porque Cristo está conmigo en esta sala hoy mismo.",   // names the low thing
            "Tal vez mañana encuentre paz si me esfuerzo lo suficiente en Cristo.", // hedging
        ]
        for line in fail {
            XCTAssertFalse(HouseRules.followsHouseRules(line, language: .es), line)
        }
    }

    // MARK: - Rebukes (Name it)

    func testRebukeRules() {
        XCTAssertTrue(HouseRules.followsRebukeRules("Fear, you have no hold on my future.", language: .en))
        XCTAssertTrue(HouseRules.followsRebukeRules("Addiction, you have no claim on my son.", language: .en))
        XCTAssertFalse(HouseRules.followsRebukeRules("Go away.", language: .en))                           // too short
        XCTAssertFalse(HouseRules.followsRebukeRules(
            "Fear, you have no hold on my future or my family or my house today.", language: .en))         // too long
        XCTAssertFalse(HouseRules.followsRebukeRules("Lord, please take this panic away from me.", language: .en))
        XCTAssertFalse(HouseRules.followsRebukeRules("Son, you have to stop drinking now.", language: .en))

        XCTAssertTrue(HouseRules.followsRebukeRules("Miedo, no tienes poder sobre mi futuro.", language: .es))
        XCTAssertTrue(HouseRules.followsRebukeRules("Adicción, no tienes derecho sobre mi hijo.", language: .es))
        XCTAssertFalse(HouseRules.followsRebukeRules("Señor, por favor quita este miedo de mí.", language: .es))
        XCTAssertFalse(HouseRules.followsRebukeRules("Hijo, deja ya esa botella ahora mismo.", language: .es))
    }

    func testBuiltInLinesFollowTheirOwnRules() {
        for language in AppLanguage.allCases {
            for terrain in Terrain.allCases {
                XCTAssertTrue(HouseRules.followsRebukeRules(terrain.builtInRebuke(language), language: language),
                              "\(terrain) \(language)")
            }
            XCTAssertTrue(HouseRules.followsHouseRules(AnswerEngine.builtInDeclaration(language), language: language),
                          "built-in declaration \(language)")
        }
    }

    func testFixtureLinesFollowTheRules() throws {
        let library = try Fixtures.library()
        for pair in library.pairs {
            for language in AppLanguage.allCases {
                let lines = try XCTUnwrap(pair.lines(language), "\(pair.id) \(language)")
                XCTAssertTrue(HouseRules.followsRebukeRules(lines.rebuke, language: language), "\(pair.id) \(language) rebuke")
                XCTAssertTrue(HouseRules.followsHouseRules(lines.declaration, rebuke: lines.rebuke, language: language),
                              "\(pair.id) \(language) declaration")
            }
        }
    }

    // MARK: - References

    func testVerseReferenceParsesAndFormats() throws {
        let one = try XCTUnwrap(VerseReference("ISA 26:3"))
        XCTAssertEqual(one.book, "ISA")
        XCTAssertEqual(one.chapter, 26)
        XCTAssertEqual(one.verse, 3)
        XCTAssertNil(one.endVerse)
        XCTAssertEqual(one.usfm, "ISA 26:3")
        XCTAssertEqual(one.verses, 3...3)

        let range = try XCTUnwrap(VerseReference("PHP 4:6-7"))
        XCTAssertEqual(range.endVerse, 7)
        XCTAssertEqual(range.usfm, "PHP 4:6-7")
        XCTAssertEqual(range.chapterAndVerseDisplay, "4:6\u{2013}7")
        XCTAssertEqual(VerseReference(" php 4:6\u{2013}7 "), range)
        XCTAssertEqual(VerseReference("1CO 13:4"), VerseReference(book: "1co", chapter: 13, verse: 4))
        XCTAssertEqual(VerseReference("PSA 23:1-1")?.endVerse, nil)

        for bad in ["Isaiah 26:3", "ISA 26", "XYZ 1:1", "ISA 0:1", "ISA 26:5-3", "", "ISA 26:3a", "ISA 26:3:4"] {
            XCTAssertNil(VerseReference(bad), bad)
        }
        XCTAssertEqual(VerseReference.bookCodes.count, 66)
    }

    func testVerseReferenceIsCodedAsItsUSFMString() throws {
        let reference = try XCTUnwrap(VerseReference("PHP 4:6-7"))
        let data = try JSONEncoder().encode([reference])
        XCTAssertEqual(String(data: data, encoding: .utf8), "[\"PHP 4:6-7\"]")
        XCTAssertEqual(try JSONDecoder().decode([VerseReference].self, from: data), [reference])
    }

    // MARK: - Language

    func testLanguageFollowsTheFirstPreferredLanguage() {
        XCTAssertEqual(AppLanguage.from(preferredLanguages: ["es-US", "en-US"]), .es)
        XCTAssertEqual(AppLanguage.from(preferredLanguages: ["es_MX"]), .es)
        XCTAssertEqual(AppLanguage.from(preferredLanguages: ["es-419"]), .es)
        XCTAssertEqual(AppLanguage.from(preferredLanguages: ["en-US", "es"]), .en)
        XCTAssertEqual(AppLanguage.from(preferredLanguages: ["fr-FR"]), .en)
        XCTAssertEqual(AppLanguage.from(preferredLanguages: []), .en)
    }

    func testTopicsMapToTerrains() {
        XCTAssertEqual(Topic.anxiety.terrain, .fear)
        XCTAssertEqual(Topic.overthinking.terrain, .fear)
        XCTAssertEqual(Topic.shame.terrain, .condemnation)
        XCTAssertEqual(Topic.healthWorries.terrain, .sickness)
        XCTAssertEqual(Topic.moneyWorries.terrain, .lack)
        XCTAssertEqual(Topic.relationships.terrain, .rejection)
    }

    // MARK: - Library file

    func testLibraryDropsBadPairsInsteadOfFailing() throws {
        let json = """
        {"version": 2, "pairs": [
          {"id": "fear-001", "terrain": "fear", "reference": "ISA 26:3",
           "en": {"rebuke": "Fear, you have no hold on my future.",
                  "declaration": "God keeps my mind in perfect peace, because I trust in Him today."},
           "keywords": {"en": ["afraid"]}},
          {"id": "worry-001", "terrain": "worry", "reference": "ISA 26:3",
           "en": {"rebuke": "a", "declaration": "b"}},
          {"id": "fear-002", "terrain": "fear", "reference": "Isaiah 26:3",
           "en": {"rebuke": "a", "declaration": "b"}},
          {"id": "fear-001", "terrain": "fear", "reference": "PHP 4:6-7",
           "en": {"rebuke": "a", "declaration": "b"}}
        ]}
        """
        let library = try AnswerLibrary(data: Data(json.utf8))
        XCTAssertEqual(library.version, 2)
        XCTAssertEqual(library.pairs.map(\.id), ["fear-001"])
        XCTAssertEqual(library.droppedPairCount, 3)
        let pair = try XCTUnwrap(library.pair(id: "fear-001"))
        XCTAssertEqual(pair.reference, VerseReference("ISA 26:3"))
        XCTAssertNotNil(pair.lines(.en))
        XCTAssertNil(pair.lines(.es))
        XCTAssertEqual(pair.keywords.en, ["afraid"])
        XCTAssertEqual(pair.keywords.es, [])
        XCTAssertFalse(library.hasPairs(in: .es))
    }

    // MARK: - Terrain classifier

    func testClassifierScoresEveryTerrainInBothLanguages() {
        let classifier = TerrainClassifier()
        XCTAssertEqual(classifier.classify("I'm afraid of the test results from my biopsy"), .sickness)
        XCTAssertEqual(classifier.classify("Covid is coming back"), .sickness)
        XCTAssertEqual(classifier.classify("Tengo miedo de los resultados de mi biopsia"), .sickness)
        XCTAssertEqual(classifier.classify("No tengo dinero para la renta"), .lack)
        XCTAssertEqual(classifier.classify("Me siento muy sola"), .abandonment)
        XCTAssertEqual(classifier.classify("Estoy muy preocupada por mañana"), .fear)
    }

    func testClassifierMatchesWordStartsNotSubstrings() {
        // "ill" must not match "still".
        XCTAssertEqual(TerrainClassifier().classify("I'm still worried"), .fear)
    }

    func testClassifierFallsBackToPreferredThenIdentity() {
        let classifier = TerrainClassifier()
        XCTAssertNil(classifier.classify("hmm"))
        XCTAssertEqual(classifier.terrain(for: "hmm", preferred: [.lack, .fear]), .lack)
        XCTAssertEqual(classifier.terrain(for: "hmm", preferred: []), .inadequacy)
    }

    func testLibraryKeywordsWidenTheClassifier() throws {
        let library = try Fixtures.library()
        // "corazón roto" is only a keyword of abandonment-002.
        XCTAssertNil(TerrainClassifier().classify("Tengo el corazón roto"))
        XCTAssertEqual(TerrainClassifier(library: library).classify("Tengo el corazón roto"), .abandonment)
    }
}
