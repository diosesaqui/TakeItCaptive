import Foundation
import CaptiveCore

/// The app's one deep link: `takeitcaptive://storm`, registered under
/// `CFBundleURLTypes` in Info.plist. The widget opens it with
/// `?from=widget`; any other `storm` link counts as opened from Home.
///
/// The widget extension cannot see app files, so it keeps its own copy of
/// `widgetURL` (`TakeItCaptiveWidget/SkyWidgetSupport.swift`). Keep the two
/// in step.
enum StormDeepLink {

    static let scheme = "takeitcaptive"
    static let host = "storm"
    static let fromQueryItem = "from"
    static let widgetSource = "widget"

    /// What the widget opens: straight into a round on the last storm.
    static let widgetURL = URL(string: "takeitcaptive://storm?from=widget")!

    /// Where a storm link came from, or nil when the URL is not a storm link.
    static func entry(for url: URL) -> StormEntry? {
        guard url.scheme?.lowercased() == scheme,
              url.host?.lowercased() == host else { return nil }
        let from = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first { $0.name == fromQueryItem }?
            .value?
            .lowercased()
        return from == widgetSource ? .widget : .home
    }
}
