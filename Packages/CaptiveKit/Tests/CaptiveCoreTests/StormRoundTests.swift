import XCTest
@testable import CaptiveCore

/// One 60-second round: strikes land in order, points by band, a speed bonus
/// on a win, a loss when time runs out, a comeback round one strike shorter,
/// and the storm calming stage by stage.
final class StormRoundTests: XCTestCase {

    // MARK: - Strikes

    func testStrikesLandInCardOrder() {
        var round = StormFixtures.round(cards: 4)
        XCTAssertEqual(round.strikesNeeded, 4)
        XCTAssertEqual(round.currentIndex, 0)
        XCTAssertEqual(round.currentCard?.id, 0)
        for expected in 0..<4 {
            let strike = round.strike(band: .steady, elapsed: TimeInterval(expected * 5))
            XCTAssertEqual(strike?.cardIndex, expected)
        }
        XCTAssertEqual(round.strikes.map(\.cardIndex), [0, 1, 2, 3])
        XCTAssertNil(round.currentIndex)
        XCTAssertNil(round.currentCard)
        XCTAssertTrue(round.isOver)
    }

    func testPointsByBandAndTapScoresAsSteady() {
        var round = StormFixtures.round(cards: 5)
        XCTAssertEqual(round.strike(band: .tap, elapsed: 1)?.points, 100)
        XCTAssertEqual(round.strike(band: .steady, elapsed: 2)?.points, 100)
        XCTAssertEqual(round.strike(band: .strong, elapsed: 3)?.points, 200)
        XCTAssertEqual(round.strike(band: .full, elapsed: 4)?.points, 300)
        XCTAssertEqual(round.strikePoints, 700)
        XCTAssertEqual(round.speedBonus, 0, "No bonus before the win")
        XCTAssertEqual(round.score, 700)
        XCTAssertNil(round.outcome)
    }

    func testWinAddsSecondsLeftTimesTen() {
        var round = StormFixtures.round(cards: 4)
        round.strike(band: .tap, elapsed: 10)
        round.strike(band: .steady, elapsed: 20)
        round.strike(band: .strong, elapsed: 30)
        let last = round.strike(band: .full, elapsed: 41.5)
        XCTAssertEqual(last?.at, 41.5)
        // 18.5 seconds left, rounded up to 19.
        XCTAssertEqual(round.outcome, .won(secondsLeft: 19, speedBonus: 190))
        XCTAssertEqual(round.speedBonus, 190)
        XCTAssertEqual(round.strikePoints, 700)
        XCTAssertEqual(round.score, 890)
    }

    func testWinOnTheLastSecondHasNoBonus() {
        var round = StormFixtures.round(cards: 4)
        for index in 0..<3 { round.strike(band: .steady, elapsed: TimeInterval(index + 1)) }
        XCTAssertNotNil(round.strike(band: .steady, elapsed: 60))
        XCTAssertEqual(round.outcome, .won(secondsLeft: 0, speedBonus: 0))
        XCTAssertEqual(round.score, 400)
    }

    func testSecondsLeftRoundsUpAndNeverGoesNegative() {
        let round = StormFixtures.round(cards: 4)
        XCTAssertEqual(round.secondsLeft(elapsed: 0), 60)
        XCTAssertEqual(round.secondsLeft(elapsed: 0.2), 60)
        XCTAssertEqual(round.secondsLeft(elapsed: 59.9), 1)
        XCTAssertEqual(round.secondsLeft(elapsed: 60), 0)
        XCTAssertEqual(round.secondsLeft(elapsed: 75), 0)
    }

    func testTimeUpLosesWithNoPenalty() {
        var round = StormFixtures.round(cards: 4)
        round.strike(band: .full, elapsed: 5)
        round.timeUp()
        XCTAssertEqual(round.outcome, .lost)
        XCTAssertTrue(round.isOver)
        XCTAssertEqual(round.strikePoints, 300, "Points already earned stay")
        XCTAssertEqual(round.speedBonus, 0)
        XCTAssertEqual(round.score, 300)
    }

    func testStrikeAfterTheClockLoses() {
        var round = StormFixtures.round(cards: 4)
        XCTAssertNil(round.strike(band: .full, elapsed: 60.5))
        XCTAssertEqual(round.outcome, .lost)
        XCTAssertTrue(round.strikes.isEmpty)
    }

    func testNoStrikesAfterTheOutcome() {
        var lost = StormFixtures.round(cards: 4)
        lost.timeUp()
        XCTAssertNil(lost.strike(band: .full, elapsed: 1))
        XCTAssertTrue(lost.strikes.isEmpty)
        XCTAssertEqual(lost.outcome, .lost)

        var won = StormFixtures.round(cards: 4)
        for index in 0..<4 { won.strike(band: .steady, elapsed: TimeInterval(index + 1)) }
        let outcome = won.outcome
        XCTAssertNil(won.strike(band: .full, elapsed: 10))
        XCTAssertEqual(won.strikes.count, 4)
        won.timeUp()
        XCTAssertEqual(won.outcome, outcome, "A win is not turned into a loss")
    }

    // MARK: - Comeback

    func testComebackDropsOneCard() {
        let round = StormFixtures.round(cards: 5, isComeback: true)
        XCTAssertTrue(round.isComeback)
        XCTAssertEqual(round.strikesNeeded, 4)
        XCTAssertEqual(round.cards.map(\.id), [0, 1, 2, 3])
    }

    func testComebackNeverGoesBelowOneCard() {
        let one = StormFixtures.round(cards: 1, isComeback: true)
        XCTAssertEqual(one.strikesNeeded, 1)
        let two = StormFixtures.round(cards: 2, isComeback: true)
        XCTAssertEqual(two.strikesNeeded, 1)
    }

    func testNonComebackKeepsEveryCard() {
        XCTAssertEqual(StormFixtures.round(cards: 6).strikesNeeded, 6)
    }

    // MARK: - Intensity and stage

    private func stages(cards count: Int) -> [StormStage] {
        var round = StormFixtures.round(cards: count)
        var seen = [round.stage]
        for index in 0..<count {
            round.strike(band: .steady, elapsed: TimeInterval(index + 1))
            seen.append(round.stage)
        }
        return seen
    }

    func testSixCardStormCalmsThroughEveryStage() {
        XCTAssertEqual(stages(cards: 6),
                       [.raging, .raging, .building, .building, .gathering, .gathering, .breaking])
    }

    func testFourCardStormCalmsThroughEveryStage() {
        XCTAssertEqual(stages(cards: 4), [.raging, .raging, .building, .gathering, .breaking])
    }

    func testThreeCardComebackStormCalmsThroughEveryStage() {
        var round = StormFixtures.round(cards: 4, isComeback: true)
        var seen = [round.stage]
        for index in 0..<3 {
            round.strike(band: .steady, elapsed: TimeInterval(index + 1))
            seen.append(round.stage)
        }
        XCTAssertEqual(seen, [.raging, .building, .gathering, .breaking])
    }

    func testIntensityFallsWithEachStrike() {
        var round = StormFixtures.round(cards: 4)
        XCTAssertEqual(round.intensity, 1, accuracy: 1e-9)
        round.strike(band: .steady, elapsed: 1)
        XCTAssertEqual(round.intensity, 0.75, accuracy: 1e-9)
        round.strike(band: .steady, elapsed: 2)
        XCTAssertEqual(round.intensity, 0.5, accuracy: 1e-9)
        round.strike(band: .steady, elapsed: 3)
        round.strike(band: .steady, elapsed: 4)
        XCTAssertEqual(round.intensity, 0, accuracy: 1e-9)
    }

    func testStageForIntensity() {
        XCTAssertEqual(StormStage.forIntensity(1), .raging)
        XCTAssertEqual(StormStage.forIntensity(0.7), .raging)
        XCTAssertEqual(StormStage.forIntensity(2.0 / 3.0), .building)
        XCTAssertEqual(StormStage.forIntensity(1 - 2.0 / 6.0), .building)
        XCTAssertEqual(StormStage.forIntensity(0.5), .building)
        XCTAssertEqual(StormStage.forIntensity(1.0 / 3.0), .gathering)
        XCTAssertEqual(StormStage.forIntensity(1 - 4.0 / 6.0), .gathering)
        XCTAssertEqual(StormStage.forIntensity(0.01), .gathering)
        XCTAssertEqual(StormStage.forIntensity(0), .breaking)
        XCTAssertEqual(StormStage.forIntensity(-0.5), .breaking)
    }

    func testCalmerAndOrder() {
        XCTAssertEqual(StormStage.raging.calmer, .building)
        XCTAssertEqual(StormStage.building.calmer, .gathering)
        XCTAssertEqual(StormStage.gathering.calmer, .breaking)
        XCTAssertEqual(StormStage.breaking.calmer, .breaking)
        XCTAssertEqual(StormStage.allCases.sorted(), [.raging, .building, .gathering, .breaking])
        XCTAssertEqual(StormStage.raging.videoName, "storm_stage3_raging")
        XCTAssertEqual(StormStage.breaking.stillName, "sky_storm_stage4_breaking")
    }
}
