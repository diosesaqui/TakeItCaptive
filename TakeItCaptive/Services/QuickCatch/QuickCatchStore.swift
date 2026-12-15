import Foundation
import WidgetKit
import CaptiveCore

extension Notification.Name {
    /// Posted on the main thread when the Quick Catch Inbox changed. Carries
    /// no user info, and never any thought text.
    static let quickCatchDidChange = Notification.Name("TakeItCaptive.quickCatchDidChange")
}

/// The Quick Catch Inbox (`QuickCatchInbox`), saved in the App Group's
/// UserDefaults so the "Catch a thought" App Shortcut can write to it without
/// opening the app, and the Quick Catch widget can show how many wait.
///
/// The text stays on the device. It is sent nowhere until the user answers
/// it, and then only through the usual capture (crisis check first).
final class QuickCatchStore: @unchecked Sendable {

    /// Same group as Storm mode (`StormProgressStore.appGroupID`).
    static let appGroupID = StormProgressStore.appGroupID
    /// The widget extension reads this key too (`QuickCatchWidgetStore`).
    static let inboxKey = "quickcatch.inbox.v1"

    static let shared = QuickCatchStore()

    private let defaults: UserDefaults
    private let lock = NSLock()

    init(defaults: UserDefaults? = UserDefaults(suiteName: QuickCatchStore.appGroupID)) {
        self.defaults = defaults ?? .standard
    }

    var inbox: QuickCatchInbox {
        lock.lock()
        defer { lock.unlock() }
        return read()
    }

    var count: Int { inbox.count }

    /// Catches a thought: the crisis check runs first, and nothing is stored
    /// for a crisis entry. `reported` is true when the caller already sent
    /// `thought_caught` (the app); the App Shortcut leaves it false and the
    /// app reports it on its next open.
    @discardableResult
    func catchThought(_ text: String, entry: CatchEntry, safety: SafetyChecking,
                      reported: Bool, now: Date = Date()) -> CatchResult {
        update { inbox in
            QuickCatcher.catchThought(text, entry: entry, safety: safety, inbox: &inbox,
                                      now: now, reported: reported)
        }
    }

    func remove(id: UUID) {
        update { $0.remove(id: id) }
    }

    /// Sends `thought_caught` for catches made while the app was closed.
    func reportUnreported(to analytics: AnalyticsTracking) {
        let taken = update { $0.takeUnreported() }
        for item in taken {
            analytics.track(.thoughtCaught(entry: item.entry))
        }
    }

    // MARK: - Storage

    @discardableResult
    private func update<T>(_ change: (inout QuickCatchInbox) -> T) -> T {
        lock.lock()
        var value = read()
        let before = value
        let result = change(&value)
        if value != before, let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: Self.inboxKey)
        }
        lock.unlock()
        if value != before {
            WidgetCenter.shared.reloadAllTimelines()
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .quickCatchDidChange, object: nil)
            }
        }
        return result
    }

    /// Call with the lock held.
    private func read() -> QuickCatchInbox {
        guard let data = defaults.data(forKey: Self.inboxKey),
              let inbox = try? JSONDecoder().decode(QuickCatchInbox.self, from: data) else {
            return QuickCatchInbox()
        }
        return inbox
    }
}
