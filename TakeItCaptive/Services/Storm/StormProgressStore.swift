import Foundation
import WidgetKit
import CaptiveCore

/// Storm mode's saved state (`StormProgress`) and the player's last storm.
///
/// `StormProgress` lives in the App Group's UserDefaults
/// (`group.com.Franchiz.TakeItCaptive`), because the widget extension reads
/// the same `lastSpokenAt` to darken on schedule without the app opening.
/// It holds no thought text. The last storm's script (its lies and
/// declarations) stays in the app's own defaults, never in the shared group.
///
/// Spec note: the Doc puts `lastSpokenAt` in Core Data. A widget extension
/// cannot open the app's Core Data store without moving the store into the
/// App Group container, so the one shared value lives here instead.
final class StormProgressStore: @unchecked Sendable {

    static let appGroupID = "group.com.Franchiz.TakeItCaptive"
    static let progressKey = "storm.progress.v1"
    static let lastScriptKey = "storm.lastScript.v1"
    /// When the last storm was started, so a new day asks for a new one.
    static let lastScriptStartedAtKey = "storm.lastScriptStartedAt.v1"
    /// Library pair ids played recently, so the next library storm prefers
    /// fresh lines.
    static let recentPairIDsKey = "storm.recentPairIDs.v1"
    static let recentPairLimit = 30

    static let shared = StormProgressStore()

    /// The App Group's defaults, or standard defaults when the group is not
    /// set up yet (the widget then shows the first-storm sky until it is).
    let shared: UserDefaults
    let local: UserDefaults
    private let lock = NSLock()

    init(shared: UserDefaults? = UserDefaults(suiteName: StormProgressStore.appGroupID),
         local: UserDefaults = .standard) {
        self.shared = shared ?? .standard
        self.local = local
    }

    // MARK: - Progress

    var progress: StormProgress {
        lock.lock()
        defer { lock.unlock() }
        return Self.decode(shared.data(forKey: Self.progressKey)) ?? StormProgress()
    }

    /// Changes the progress, saves it and asks the widget to redraw.
    func update(_ change: (inout StormProgress) -> Void) {
        lock.lock()
        var value = Self.decode(shared.data(forKey: Self.progressKey)) ?? StormProgress()
        change(&value)
        if let data = try? JSONEncoder().encode(value) {
            shared.set(data, forKey: Self.progressKey)
        }
        lock.unlock()
        WidgetCenter.shared.reloadAllTimelines()
        NotificationCenter.default.post(name: .stormProgressDidChange, object: nil)
    }

    var skyState: SkyState { StormSky.state(lastSpokenAt: progress.lastSpokenAt) }

    // MARK: - Last storm

    var lastScript: StormScript? {
        Self.decode(local.data(forKey: Self.lastScriptKey))
    }

    /// When `lastScript` was started; nil for one saved before this was kept.
    var lastScriptStartedAt: Date? {
        local.object(forKey: Self.lastScriptStartedAtKey) as? Date
    }

    func saveLastScript(_ script: StormScript, now: Date = Date()) {
        local.set(StormDay.startedAt(saving: script, over: lastScript, lastStartedAt: lastScriptStartedAt, now: now),
                  forKey: Self.lastScriptStartedAtKey)
        if let data = try? JSONEncoder().encode(script) {
            local.set(data, forKey: Self.lastScriptKey)
        }
        let ids = script.pairs.compactMap(\.id)
        guard !ids.isEmpty else { return }
        var recent = local.stringArray(forKey: Self.recentPairIDsKey) ?? []
        recent.removeAll { ids.contains($0) }
        recent.append(contentsOf: ids)
        local.set(Array(recent.suffix(Self.recentPairLimit)), forKey: Self.recentPairIDsKey)
    }

    var recentPairIDs: Set<String> {
        Set(local.stringArray(forKey: Self.recentPairIDsKey) ?? [])
    }

    // MARK: - Helpers

    private static func decode<T: Decodable>(_ data: Data?) -> T? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}

extension Notification.Name {
    /// Posted after every `StormProgressStore.update`, so Home's sky and
    /// counter refresh.
    static let stormProgressDidChange = Notification.Name("stormProgressDidChange")
}
