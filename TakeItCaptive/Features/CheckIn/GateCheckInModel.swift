import Foundation
import Combine
import CaptiveCore

/// The morning ("Guard the gate") and evening ("Review the gate") check-ins,
/// asked right on Home as a short list of questions, one at a time. Each
/// yes asks what it's saying; those words are caught to the Inbox (crisis
/// check first) and listed at the end, each ready to answer through the
/// usual sort ("Whose voice is this?") and answer.
@MainActor
final class GateCheckInModel: ObservableObject {

    /// The check-in open on Home, nil when the card is closed.
    @Published private(set) var slot: CheckInSlot?
    @Published private(set) var walk = GateWalk(slot: .morning)
    /// True after "Yes", while the field for what it's saying is up.
    @Published private(set) var isWriting = false
    @Published var draft = ""
    /// Caught during this check-in and still waiting, in question order.
    @Published private(set) var caught: [CaughtThought] = []
    /// Evening: active thoughts to mark if they came back, most recent first.
    @Published private(set) var activeThoughts: [ThoughtRecord] = []
    @Published private(set) var markedCameBack: Set<UUID> = []
    /// Evening: caught today and still waiting (this check-in's catches too).
    @Published private(set) var waitingToday: [CaughtThought] = []
    @Published var errorMessage: String?

    private let capture: CaptureHandling
    private let storage: StorageService
    private let quickCatch: QuickCatchStore
    private let progress: CheckInProgressStore
    private let safety: SafetyChecking
    private let analytics: AnalyticsTracking
    private var caughtIDs: [UUID] = []
    private var finished = false

    /// How many active thoughts the evening list shows.
    static let cameBackListLimit = 5

    init(capture: CaptureHandling, storage: StorageService, quickCatch: QuickCatchStore,
         progress: CheckInProgressStore, safety: SafetyChecking, analytics: AnalyticsTracking) {
        self.capture = capture
        self.storage = storage
        self.quickCatch = quickCatch
        self.progress = progress
        self.safety = safety
        self.analytics = analytics
    }

    var isOpen: Bool { slot != nil }

    // MARK: - Open and close

    /// Opens the card on Home (`checkin_started`). Opening the one already
    /// open keeps where they are.
    func open(_ slot: CheckInSlot) async {
        guard self.slot != slot else { return }
        var active: [ThoughtRecord] = []
        if slot == .evening {
            let thoughts = (try? await storage.allThoughts()) ?? []
            active = Array(thoughts.filter { !$0.isOvercome }
                .sorted { ($0.lastSpokenAt ?? $0.createdAt) > ($1.lastSpokenAt ?? $1.createdAt) }
                .prefix(Self.cameBackListLimit))
        }
        activeThoughts = active
        markedCameBack = []
        walk = GateWalk(slot: slot, hasActiveThoughts: !active.isEmpty)
        isWriting = false
        draft = ""
        caught = []
        caughtIDs = []
        finished = false
        errorMessage = nil
        self.slot = slot
        refreshWaiting()
        analytics.track(.checkinStarted(slot: slot))
    }

    /// Closes the card. Closing before the end doesn't count as done, so
    /// Home keeps offering it.
    func close() {
        slot = nil
        isWriting = false
        draft = ""
    }

    // MARK: - Answering

    var canCatch: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func sayYes() {
        guard let question = walk.current else { return }
        if question.asksForWords {
            draft = walk.words[question] ?? ""
            isWriting = true
        } else {
            answerCameBack()
        }
    }

    func sayNo() {
        guard let slot, let question = walk.answerNo() else { return }
        isWriting = false
        draft = ""
        analytics.track(.checkinQuestionAnswered(slot: slot, question: question, reply: .no))
        finishIfDone()
    }

    /// Catches what it's saying (crisis check first) and moves on. Returns
    /// false for a crisis entry; the view shows the crisis screen and the
    /// words are not kept.
    func catchIt() -> Bool {
        guard let slot, let question = walk.current else { return true }
        guard canCatch else {
            sayNo()
            return true
        }
        switch quickCatch.catchThought(draft, entry: .checkin, safety: safety, reported: true) {
        case .caught(let item):
            analytics.track(.thoughtCaught(entry: .checkin))
            caughtIDs.append(item.id)
            walk.answerYes(item.text)
            analytics.track(.checkinQuestionAnswered(slot: slot, question: question, reply: .yes))
            isWriting = false
            draft = ""
            refreshCaught()
            finishIfDone()
            return true
        case .crisis:
            analytics.track(.safetyScreenShown)
            draft = ""
            return false
        case .empty:
            sayNo()
            return true
        }
    }

    /// "Next" under the came-back list.
    func answerCameBack() {
        guard let slot, walk.current == .cameBack else { return }
        let reply: GateReply = markedCameBack.isEmpty ? .no : .yes
        walk.answerList(markedAny: !markedCameBack.isEmpty)
        analytics.track(.checkinQuestionAnswered(slot: slot, question: .cameBack, reply: reply))
        finishIfDone()
    }

    /// From the field back to Yes / No, or to the question before.
    func back() {
        if isWriting {
            isWriting = false
            draft = ""
        } else {
            walk.back()
        }
    }

    func markCameBack(_ record: ThoughtRecord) async {
        guard !markedCameBack.contains(record.id) else { return }
        markedCameBack.insert(record.id)
        do {
            let updated = try await capture.markCameBack(thoughtID: record.id)
            if let index = activeThoughts.firstIndex(where: { $0.id == updated.id }) {
                activeThoughts[index] = updated
            }
        } catch {
            markedCameBack.remove(record.id)
            errorMessage = String(localized: "That didn't save. Please try again.")
        }
    }

    // MARK: - The end

    /// The Inbox changed (an answer removed a catch): drop what's gone.
    func refreshFromInbox() {
        guard isOpen else { return }
        refreshCaught()
        refreshWaiting()
    }

    /// The list at the end: this check-in's catches in the morning, every
    /// catch still waiting from today in the evening.
    var toAnswer: [CaughtThought] {
        slot == .evening ? waitingToday : caught
    }

    private func refreshCaught() {
        let pending = Dictionary(quickCatch.inbox.pending.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        caught = caughtIDs.compactMap { pending[$0] }
    }

    private func refreshWaiting() {
        waitingToday = quickCatch.inbox.caughtToday()
    }

    /// Done once the last question is answered: counts for the day
    /// (`checkin_completed`), so Home stops offering it.
    private func finishIfDone() {
        guard let slot, walk.isFinished, !finished else { return }
        finished = true
        refreshWaiting()
        progress.markCompleted(slot)
        analytics.track(.checkinCompleted(slot: slot, itemsAnswered: walk.yesCount))
    }
}
