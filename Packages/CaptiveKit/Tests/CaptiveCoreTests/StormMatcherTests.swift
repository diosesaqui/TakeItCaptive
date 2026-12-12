import XCTest
@testable import CaptiveCore

/// Matching what the player said against the card (70% word overlap, accents,
/// stumbles and swaps forgiven) and the loudness bands.
final class StormMatcherTests: XCTestCase {

    // A 10-word card, so each word is 10%.
    private let tenWords = "God keeps my mind in perfect peace because I trust"

    // MARK: - DeclarationMatcher

    func testExactWordsMatchFully() {
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: tenWords, declaration: tenWords), 1, accuracy: 1e-9)
        XCTAssertTrue(DeclarationMatcher.isMatch(spoken: tenWords, declaration: tenWords))
    }

    func testPunctuationAndCaseAreIgnored() {
        let card = "Fear, you have no place in my house, because my God is with me."
        let heard = "FEAR you have NO place in my house because my god is with me"
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: heard, declaration: card), 1, accuracy: 1e-9)
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: "I'm free!", declaration: "im free"), 1, accuracy: 1e-9)
    }

    func testAccentsAreFolded() {
        let card = "Le entrego cada preocupación a Dios con gratitud, y su paz guarda mi corazón."
        let heard = "le entrego cada preocupacion a dios con gratitud y su paz guarda mi corazon"
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: heard, declaration: card), 1, accuracy: 1e-9)
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: "el senor es mi sanador",
                                                  declaration: "El Señor es mi sanador"), 1, accuracy: 1e-9)
    }

    func testAStumbleStillCounts() {
        let card = "I am righteous in Christ and I stand in His grace today"
        let heard = "I am righteus in Christ and I stand in His grace today"
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: heard, declaration: card), 1, accuracy: 1e-9)
        XCTAssertTrue(DeclarationMatcher.isNear("righteus", "righteous"))
        XCTAssertTrue(DeclarationMatcher.isNear("heeled", "healed"))
    }

    func testShortWordsMustMatchExactly() {
        XCTAssertFalse(DeclarationMatcher.isNear("am", "an"))
        XCTAssertFalse(DeclarationMatcher.isNear("his", "has"))
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: "I an free", declaration: "I am free"), 2.0 / 3.0, accuracy: 1e-9)
    }

    func testWordSwapsStillCount() {
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: "I am free and I am loved",
                                                  declaration: "I am loved and I am free"), 1, accuracy: 1e-9)
        // One word swapped for another: 9 of 10.
        let heard = "God keeps my mind in total peace because I trust"
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: heard, declaration: tenWords), 0.9, accuracy: 1e-9)
        XCTAssertTrue(DeclarationMatcher.isMatch(spoken: heard, declaration: tenWords))
    }

    func testSeventyPercentIsAMatch() {
        let heard = "God keeps my mind in perfect peace" // 7 of 10
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: heard, declaration: tenWords), 0.7, accuracy: 1e-9)
        XCTAssertTrue(DeclarationMatcher.isMatch(spoken: heard, declaration: tenWords))
    }

    func testJustAboveSeventyPercentIsAMatch() {
        let card = "I am held by God and His peace guards my heart today always" // 13 words
        let heard = "I am held by God and His peace guards my" // 10 of 13
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: heard, declaration: card), 10.0 / 13.0, accuracy: 1e-9)
        XCTAssertTrue(DeclarationMatcher.isMatch(spoken: heard, declaration: card))
    }

    func testJustBelowSeventyPercentIsNotAMatch() {
        XCTAssertFalse(DeclarationMatcher.isMatch(spoken: "God keeps my mind in perfect", declaration: tenWords)) // 6 of 10
        let card = "I am held by God and His peace guards my heart today always"
        let heard = "I am held by God and His peace guards" // 9 of 13, 69%
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: heard, declaration: card), 9.0 / 13.0, accuracy: 1e-9)
        XCTAssertFalse(DeclarationMatcher.isMatch(spoken: heard, declaration: card))
    }

    func testCustomThreshold() {
        let heard = "God keeps my mind in perfect" // 60%
        XCTAssertTrue(DeclarationMatcher.isMatch(spoken: heard, declaration: tenWords, threshold: 0.5))
        XCTAssertFalse(DeclarationMatcher.isMatch(spoken: tenWords, declaration: tenWords, threshold: 1.01))
    }

    func testEmptyStringsNeverMatch() {
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: "", declaration: tenWords), 0)
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: tenWords, declaration: ""), 0)
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: "", declaration: ""), 0)
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: "!!! ...", declaration: tenWords), 0)
        XCTAssertFalse(DeclarationMatcher.isMatch(spoken: "", declaration: tenWords))
        XCTAssertFalse(DeclarationMatcher.isMatch(spoken: "", declaration: ""))
    }

    func testRepeatedWordsDoNotOverCount() {
        let card = "I am loved and I am free in Christ today" // i, am appear twice each
        let heard = "I I I I I I am am am am"
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: heard, declaration: card), 0.4, accuracy: 1e-9)
        XCTAssertFalse(DeclarationMatcher.isMatch(spoken: heard, declaration: card))
        XCTAssertEqual(DeclarationMatcher.overlap(spoken: "peace peace peace peace", declaration: tenWords),
                       0.1, accuracy: 1e-9)
    }

    func testWordsAreNormalised() {
        XCTAssertEqual(DeclarationMatcher.words("  Fear, you're DONE!  Señor "), ["fear", "youre", "done", "senor"])
        XCTAssertEqual(DeclarationMatcher.words(""), [])
    }

    // MARK: - LoudnessBand

    func testBandThresholds() {
        XCTAssertEqual(LoudnessBand.band(averageDB: -60), .steady)
        XCTAssertEqual(LoudnessBand.band(averageDB: -24.01), .steady)
        XCTAssertEqual(LoudnessBand.band(averageDB: -24), .strong)
        XCTAssertEqual(LoudnessBand.band(averageDB: -15.01), .strong)
        XCTAssertEqual(LoudnessBand.band(averageDB: -15), .full)
        XCTAssertEqual(LoudnessBand.band(averageDB: 0), .full)
    }

    func testBandUsesTheCalibration() {
        let calibration = LoudnessBand.Calibration(strongFromDB: -40, fullFromDB: -30)
        XCTAssertEqual(LoudnessBand.band(averageDB: -41, calibration: calibration), .steady)
        XCTAssertEqual(LoudnessBand.band(averageDB: -35, calibration: calibration), .strong)
        XCTAssertEqual(LoudnessBand.band(averageDB: -30, calibration: calibration), .full)
    }

    func testSpokenBandsAreNeverTap() {
        for db in stride(from: Float(-120), through: 0, by: 5) {
            XCTAssertNotEqual(LoudnessBand.band(averageDB: db), .tap)
        }
    }

    func testMultipliersAndOrder() {
        XCTAssertEqual(LoudnessBand.tap.multiplier, 1)
        XCTAssertEqual(LoudnessBand.steady.multiplier, 1)
        XCTAssertEqual(LoudnessBand.strong.multiplier, 2)
        XCTAssertEqual(LoudnessBand.full.multiplier, 3)
        XCTAssertLessThan(LoudnessBand.tap, .steady)
        XCTAssertLessThan(LoudnessBand.strong, .full)
        XCTAssertEqual(LoudnessBand.allCases.map(\.name), ["tap", "steady", "strong", "full"])
    }
}
