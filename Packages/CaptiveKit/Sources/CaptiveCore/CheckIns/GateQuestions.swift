import Foundation

// MARK: - Guided check-in questions

/// One question a check-in asks, right on Home. Raw values are sent to
/// analytics (`checkin_question_answered`), so never rename one. The words
/// live in the app's String Catalog (`GateQuestion+Display.swift`).
public enum GateQuestion: String, Codable, CaseIterable, Sendable, Hashable {
    /// "Is your body talking to you?"
    case body
    /// "Is your bank account talking to you?"
    case money
    /// "Are thoughts coming that don't line up with God's word?"
    case word
    /// "Is a person or a conversation talking to you?"
    case people
    /// "Is tomorrow talking to you?" (worry about what's ahead)
    case tomorrow
    /// Evening: "Did any of these come back today?" over the active thoughts.
    case cameBack = "came_back"
    /// Evening: "Did anything else try to get in today?"
    case anythingElse = "anything_else"

    /// The morning ("Guard the gate") questions, in order.
    public static let morning: [GateQuestion] = [.body, .money, .word, .people, .tomorrow]

    /// The evening ("Review the gate") questions, in order. "Did any of these
    /// come back?" is asked only when there are active thoughts to show.
    public static func evening(hasActiveThoughts: Bool) -> [GateQuestion] {
        hasActiveThoughts ? [.cameBack, .anythingElse] : [.anythingElse]
    }

    public static func questions(for slot: CheckInSlot, hasActiveThoughts: Bool) -> [GateQuestion] {
        switch slot {
        case .morning: return morning
        case .evening: return evening(hasActiveThoughts: hasActiveThoughts)
        }
    }

    /// Whether a yes opens a field for what it's saying. "Did any of these
    /// come back?" is answered on its list instead.
    public var asksForWords: Bool {
        self != .cameBack
    }
}

/// How a question was answered (analytics `answer`).
public enum GateReply: String, Codable, Sendable, Hashable {
    /// Yes, and they wrote what it's saying (or marked a thought that came back).
    case yes
    case no
}

/// Walking through a check-in's questions one at a time. Pure, so it can be
/// tested anywhere; the app's `GateCheckInModel` drives it from Home.
public struct GateWalk: Equatable, Sendable {

    public let slot: CheckInSlot
    public let questions: [GateQuestion]
    /// The question on screen; equal to `questions.count` once finished.
    public private(set) var index = 0
    /// What they wrote for each question answered yes, by question.
    public private(set) var words: [GateQuestion: String] = [:]
    /// The reply to each question answered so far.
    public private(set) var replies: [GateQuestion: GateReply] = [:]

    public init(slot: CheckInSlot, hasActiveThoughts: Bool = false) {
        self.slot = slot
        self.questions = GateQuestion.questions(for: slot, hasActiveThoughts: hasActiveThoughts)
    }

    /// The question on screen, nil once every one is answered.
    public var current: GateQuestion? {
        questions.indices.contains(index) ? questions[index] : nil
    }

    public var isFinished: Bool { index >= questions.count }

    /// 1-based position for "1 of 5".
    public var position: Int { min(index + 1, questions.count) }

    /// "No" to the question on screen. Returns the question answered.
    @discardableResult
    public mutating func answerNo() -> GateQuestion? {
        guard let question = current else { return nil }
        words[question] = nil
        replies[question] = .no
        index += 1
        return question
    }

    /// "Yes" with what it's saying. Blank words count as no, so an empty
    /// field never stores an empty thought. Returns the question answered.
    @discardableResult
    public mutating func answerYes(_ text: String) -> GateQuestion? {
        guard let question = current else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return answerNo() }
        words[question] = trimmed
        replies[question] = .yes
        index += 1
        return question
    }

    /// Moves on from a question answered somewhere else (the came-back list):
    /// `yes` when they marked at least one thought.
    @discardableResult
    public mutating func answerList(markedAny: Bool) -> GateQuestion? {
        guard let question = current else { return nil }
        replies[question] = markedAny ? .yes : .no
        index += 1
        return question
    }

    /// Back to the question before, keeping what they wrote for it.
    public mutating func back() {
        guard index > 0 else { return }
        index -= 1
    }

    /// What they wrote, in question order.
    public var answeredWords: [(question: GateQuestion, text: String)] {
        questions.compactMap { question in words[question].map { (question, $0) } }
    }

    /// How many questions were answered yes.
    public var yesCount: Int {
        replies.values.filter { $0 == .yes }.count
    }
}
