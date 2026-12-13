import Foundation

/// The App Store "Write a Review" page for Take It Captive, opened from the
/// Rate row in Settings.
///
/// Apple's guidelines (5.6.1) don't allow asking for a particular star count
/// or rewarding a rating, so the row only invites a rating and the page lets
/// the person pick any stars. The native prompt (`ReviewPromptPolicy`) is
/// limited to 3 a year; this link always works, which is why Apple suggests
/// it for a button the user taps.
public enum AppStoreReviewLink {
    /// Take It Captive's Apple ID: App Store Connect, App Information,
    /// "Apple ID". Not the bundle id.
    public static let appID = "6846272019"

    /// `https://apps.apple.com/app/id<appID>?action=write-review`, which opens
    /// the App Store app on the review sheet. Nil when `appID` isn't a plain
    /// number, so a bad id hides the row instead of opening a broken page.
    public static func writeReviewURL(appID: String = appID) -> URL? {
        guard !appID.isEmpty, appID.allSatisfy(\.isASCII), appID.allSatisfy(\.isNumber) else { return nil }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "apps.apple.com"
        components.path = "/app/id\(appID)"
        components.queryItems = [URLQueryItem(name: "action", value: "write-review")]
        return components.url
    }
}
