import UIKit
import CaptiveCore

/// Opens SpeakLife: the app itself when it is installed, otherwise its App
/// Store page. `speaklife` must be listed under `LSApplicationQueriesSchemes`
/// in Info.plist, or `canOpenURL` always answers false.
enum SpeakLifeOpener {
    /// SpeakLife registers this scheme in its own Info.plist.
    static let appURL = URL(string: "speaklife://")!

    /// TODO(attribution): add an App Store campaign token (pt/ct) once
    /// SpeakLife's provider token is known, so installs from this app show up
    /// in App Store Connect's sources.
    static let appStoreURL = URL(string: "https://apps.apple.com/app/speaklife-bible-affirmations/id1617492998")!

    @MainActor
    static func open(placement: BridgePlacement, analytics: AnalyticsTracking) {
        analytics.track(.speaklifeBridgeTapped(placement: placement))

        let target = UIApplication.shared.canOpenURL(appURL) ? appURL : appStoreURL
        Task { @MainActor in
            let opened = await UIApplication.shared.open(target, options: [:])
            // If SpeakLife looked installed but would not open, fall back to
            // the App Store page so the tap never goes nowhere.
            if !opened && target == appURL {
                _ = await UIApplication.shared.open(appStoreURL, options: [:])
            }
        }
    }
}
