import Foundation
import Combine
import CaptiveCore

/// History: every thought, newest first, split into Active and Overcome.
/// Always readable, including after the free allowance runs out.
@MainActor
final class HistoryViewModel: ObservableObject {

    @Published private(set) var active: [ThoughtRecord] = []
    @Published private(set) var overcome: [ThoughtRecord] = []
    @Published private(set) var hasLoaded = false
    @Published var errorMessage: String?

    private let storage: StorageService
    private let capture: CaptureHandling
    private let rescheduleReminders: () async -> Void

    init(storage: StorageService,
         capture: CaptureHandling,
         rescheduleReminders: @escaping () async -> Void) {
        self.storage = storage
        self.capture = capture
        self.rescheduleReminders = rescheduleReminders
    }

    var isEmpty: Bool { active.isEmpty && overcome.isEmpty }

    func load() async {
        do {
            let all = try await storage.allThoughts()
            active = all.filter { !$0.isOvercome }
            overcome = all.filter { $0.isOvercome }
        } catch {
            errorMessage = String(localized: "We couldn't load your thoughts just now.")
        }
        hasLoaded = true
    }

    /// "It came back": logs a return of a saved thought.
    func markCameBack(_ record: ThoughtRecord) async {
        do {
            try await capture.markCameBack(thoughtID: record.id)
            await load()
        } catch {
            errorMessage = String(localized: "That didn't save. Please try again.")
        }
    }

    /// Marks a thought overcome (stops its reminders) or moves it back.
    func setOvercome(_ record: ThoughtRecord, _ isOvercome: Bool) async {
        do {
            try await capture.setOvercome(thoughtID: record.id, isOvercome)
            await rescheduleReminders()
            await load()
        } catch {
            errorMessage = String(localized: "That didn't save. Please try again.")
        }
    }
}
