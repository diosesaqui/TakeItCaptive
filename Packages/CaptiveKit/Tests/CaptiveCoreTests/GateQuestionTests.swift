import XCTest
@testable import CaptiveCore

/// The guided check-in questions asked on Home.
final class GateQuestionTests: XCTestCase {

    func testRawValuesArePinned() {
        XCTAssertEqual(GateQuestion.allCases.map(\.rawValue),
                       ["body", "money", "word", "people", "tomorrow", "came_back", "anything_else"])
        XCTAssertEqual(GateReply.yes.rawValue, "yes")
        XCTAssertEqual(GateReply.no.rawValue, "no")
    }

    func testMorningAsksBodyMoneyWordFirst() {
        XCTAssertEqual(GateQuestion.questions(for: .morning, hasActiveThoughts: true),
                       [.body, .money, .word, .people, .tomorrow])
        XCTAssertEqual(GateWalk(slot: .morning).questions, GateQuestion.morning)
    }

    func testEveningSkipsCameBackWithNothingToMark() {
        XCTAssertEqual(GateQuestion.questions(for: .evening, hasActiveThoughts: true), [.cameBack, .anythingElse])
        XCTAssertEqual(GateQuestion.questions(for: .evening, hasActiveThoughts: false), [.anythingElse])
        XCTAssertFalse(GateQuestion.cameBack.asksForWords)
        XCTAssertTrue(GateQuestion.body.asksForWords)
    }

    func testWalkThroughTheMorning() {
        var walk = GateWalk(slot: .morning)
        XCTAssertEqual(walk.current, .body)
        XCTAssertEqual(walk.position, 1)

        XCTAssertEqual(walk.answerYes("  This headache means something is wrong  "), .body)
        XCTAssertEqual(walk.answerNo(), .money)
        XCTAssertEqual(walk.answerYes("God is tired of me"), .word)
        XCTAssertEqual(walk.current, .people)
        XCTAssertEqual(walk.position, 4)
        walk.answerNo()
        walk.answerNo()

        XCTAssertTrue(walk.isFinished)
        XCTAssertNil(walk.current)
        XCTAssertEqual(walk.position, 5)
        XCTAssertNil(walk.answerNo())
        XCTAssertEqual(walk.answeredWords.map { $0.question }, [.body, .word])
        XCTAssertEqual(walk.answeredWords.map { $0.text },
                       ["This headache means something is wrong", "God is tired of me"])
        XCTAssertEqual(walk.yesCount, 2)
        XCTAssertEqual(walk.replies[.money], .no)
    }

    func testBlankWordsCountAsNo() {
        var walk = GateWalk(slot: .morning)
        XCTAssertEqual(walk.answerYes("   \n "), .body)
        XCTAssertEqual(walk.replies[.body], .no)
        XCTAssertTrue(walk.answeredWords.isEmpty)
        XCTAssertEqual(walk.current, .money)
    }

    func testBackKeepsWordsAndAnsweringAgainReplaces() {
        var walk = GateWalk(slot: .morning)
        walk.answerYes("Bills are piling up")
        walk.back()
        XCTAssertEqual(walk.current, .body)
        XCTAssertEqual(walk.words[.body], "Bills are piling up")
        walk.answerNo()
        XCTAssertNil(walk.words[.body])
        XCTAssertEqual(walk.replies[.body], .no)

        var start = GateWalk(slot: .morning)
        start.back()
        XCTAssertEqual(start.current, .body)
    }

    func testEveningCameBackList() {
        var walk = GateWalk(slot: .evening, hasActiveThoughts: true)
        XCTAssertEqual(walk.answerList(markedAny: true), .cameBack)
        XCTAssertEqual(walk.replies[.cameBack], .yes)
        XCTAssertEqual(walk.current, .anythingElse)
        walk.answerNo()
        XCTAssertTrue(walk.isFinished)
        XCTAssertEqual(walk.yesCount, 1)
    }

    func testQuestionAnsweredEvent() {
        let event = AnalyticsEvent.checkinQuestionAnswered(slot: .morning, question: .money, reply: .yes)
        XCTAssertEqual(event.name, "checkin_question_answered")
        XCTAssertEqual(event.properties, ["slot": "morning", "question": "money", "answer": "yes"])
    }
}
