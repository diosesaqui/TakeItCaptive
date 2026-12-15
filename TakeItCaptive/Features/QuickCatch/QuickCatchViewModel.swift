import Foundation
import Combine
import CaptiveCore

/// Quick Catch: one field, one button. The thought waits in the Inbox to be
/// answered later; catching is free.
@MainActor
final class QuickCatchViewModel: ObservableObject {

    enum Outcome: Equatable {
        case caught
        case crisis
    }

    @Published var text = ""
    @Published private(set) var didCatch = false

    let entry: CatchEntry
    private let store: QuickCatchStore
    private let safety: SafetyChecking
    private let analytics: AnalyticsTracking

    init(entry: CatchEntry, store: QuickCatchStore, safety: SafetyChecking, analytics: AnalyticsTracking) {
        self.entry = entry
        self.store = store
        self.safety = safety
        self.analytics = analytics
    }

    var canCatch: Bool {
        !didCatch && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Crisis check first; nothing is stored for a crisis entry.
    func catchIt() -> Outcome? {
        guard canCatch else { return nil }
        switch store.catchThought(text, entry: entry, safety: safety, reported: true) {
        case .caught:
            analytics.track(.thoughtCaught(entry: entry))
            didCatch = true
            text = ""
            return .caught
        case .crisis:
            analytics.track(.safetyScreenShown)
            return .crisis
        case .empty:
            return nil
        }
    }
}
