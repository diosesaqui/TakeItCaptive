import Foundation
import CaptiveCore

// The widget extension cannot see the app's files, so the few things it
// shares with the app are repeated here. Keep them in step with:
//   - StormProgressStore (TakeItCaptive/Services/Storm/StormProgressStore.swift):
//     the App Group id and the progress key.
//   - StormDeepLink (TakeItCaptive/Services/Storm/StormDeepLink.swift):
//     the URL a widget tap opens.

/// Reads Storm mode's saved progress from the App Group, the same JSON the
/// app writes (`StormProgress`, `JSONEncoder` defaults).
enum SkyWidgetStore {
    static let appGroupID = "group.com.Franchiz.TakeItCaptive"
    static let progressKey = "storm.progress.v1"

    /// The saved progress, or a fresh one (the first-storm sky) when nothing
    /// is saved yet or the App Group is not set up.
    static func progress() -> StormProgress {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = defaults.data(forKey: progressKey),
              let progress = try? JSONDecoder().decode(StormProgress.self, from: data) else {
            return StormProgress()
        }
        return progress
    }
}

enum SkyWidgetLinks {
    /// Opens the app straight into a round on the last storm. Same value as
    /// `StormDeepLink.widgetURL` in the app.
    static let stormURL = URL(string: "takeitcaptive://storm?from=widget")!
}
