import Foundation
import Combine
import CaptiveCore

/// A morning ("Guard the gate", 30 seconds) or evening ("Review the gate",
/// 60 seconds) check-in.
@MainActor
final class CheckInViewModel: ObservableObject {

    @Published var catchText = ""
    /// Morning: what they caught on this screen.
    @Published private(set) var caughtHere = 0
    /// Morning: the declaration of the thought they spoke most recently.
    @Published private(set) var todaysDeclaration: ThoughtRecord?
    /// Evening: caught today and still waiting, newest first.
    @Published private(set) var caughtToday: [CaughtThought] = []
    /// Evening: active thoughts to mark if they came back, most recent first.
    @Published private(set) var activeThoughts: [ThoughtRecord] = []
    @Published private(set) var markedCameBack: Set<UUID> = []
    @Published var errorMessage: String?

    let slot: CheckInSlot
    private let capture: CaptureHandling
    private let storage: StorageService
    private let quickCatch: QuickCatchStore
    private let progress: CheckInProgressStore
    private let safety: SafetyChecking
    private let analytics: AnalyticsTracking
    private var started = false
    private var finished = false
    /// Inbox items caught today when the evening check-in opened, so the
    /// ones answered or let go during it count as answered.
    private var openingCatchIDs: Set<UUID> = []

    /// How many active thoughts the evening list shows.
    static let cameBackListLimit = 5

    init(slot: CheckInSlot, capture: CaptureHandling, storage: StorageService, quickCatch: QuickCatchStore,
         progress: CheckInProgressStore, safety: SafetyChecking, analytics: AnalyticsTracking) {
        self.slot = slot
        self.capture = capture
        self.storage = storage
        self.quickCatch = quickCatch
        self.progress = progress
        self.safety = safety
        self.analytics = analytics
    }

    var verse: BundledVerse {
        BundledVerse(slot == .morning ? ScriptureRef.proverbs4v23 : ScriptureRef.psalm139v23)
    }

    /// `checkin_started`, once per screen.
    func start() {
        guard !started else { return }
        started = true
        analytics.track(.checkinStarted(slot: slot))
        openingCatchIDs = Set(quickCatch.inbox.caughtToday().map(\.id))
    }

    func load() async {
        caughtToday = quickCatch.inbox.caughtToday()
        let thoughts = (try? await storage.allThoughts()) ?? []
        let active = thoughts.filter { !$0.isOvercome }
        todaysDeclaration = active.max { ($0.lastSpokenAt ?? $0.createdAt) < ($1.lastSpokenAt ?? $1.createdAt) }
        activeThoughts = Array(active.sorted { ($0.lastSpokenAt ?? $0.createdAt) > ($1.lastSpokenAt ?? $1.createdAt) }
            .prefix(Self.cameBackListLimit))
    }

    // MARK: - Morning

    var canCatch: Bool {
        !catchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// "What's trying to get in today?" goes to the Inbox, crisis check first.
    /// Returns false for a crisis entry (the view shows the crisis screen).
    func catchIt() -> Bool {
        guard canCatch else { return true }
        switch quickCatch.catchThought(catchText, entry: .checkin, safety: safety, reported: true) {
        case .caught:
            analytics.track(.thoughtCaught(entry: .checkin))
            caughtHere += 1
            catchText = ""
            return true
        case .crisis:
            analytics.track(.safetyScreenShown)
            return false
        case .empty:
            return true
        }
    }

    // MARK: - Evening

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

    // MARK: - Done

    var itemsAnswered: Int {
        switch slot {
        case .morning:
            return caughtHere
        case .evening:
            let stillWaiting = Set(quickCatch.inbox.items.map(\.id))
            return markedCameBack.count + openingCatchIDs.subtracting(stillWaiting).count
        }
    }

    func finish() {
        guard !finished else { return }
        finished = true
        progress.markCompleted(slot)
        analytics.track(.checkinCompleted(slot: slot, itemsAnswered: itemsAnswered))
    }
}
