import Foundation
import os
import CaptiveCore
#if canImport(PostHog)
import PostHog
#endif

/// The one analytics door. Everything goes through `AnalyticsTracking` with a
/// typed `AnalyticsEvent`, whose properties are enums, numbers and fixed
/// strings only, so thought text cannot reach any destination.
///
/// - `PostHogAPIKey` set in Info.plist and the PostHog package linked: events
///   go to PostHog (session replay off), and are also logged in DEBUG builds.
/// - Otherwise: events are only logged with `os.Logger`.
///
/// The posthog-ios package (3.59.3+, same as SpeakLife) is linked in the
/// Xcode project. Key and host come from Config/Secrets.xcconfig
/// (POSTHOG_API_KEY, POSTHOG_HOST); with no key the app only logs.
/// TODO(analytics): Meta SDK (facebook-ios-sdk, FacebookCore) for Meta ads
/// attribution: log install (automatic app events), trial start
/// (`.subscription(.trialStarted, details:)` -> `StartTrial`) and subscribe
/// (`.subscription(.converted, details:)` -> `Subscribe`). Rely on Aggregated Event
/// Measurement; no tracking-permission prompt in v1. Add it here as a third
/// `AnalyticsTracking` sink so no screen calls Meta directly.
enum AnalyticsService {

    static func live() -> AnalyticsTracking {
        let logger = LoggingAnalytics()
        #if canImport(PostHog)
        if let apiKey = postHogAPIKey {
            let postHog = PostHogAnalytics(apiKey: apiKey, host: postHogHost)
            #if DEBUG
            return MultiAnalytics(sinks: [postHog, logger])
            #else
            return postHog
            #endif
        }
        #endif
        return logger
    }

    /// `PostHogAPIKey` from Info.plist, or nil when missing, empty or an
    /// unexpanded build setting. A PostHog project key is public and
    /// write-only, so it may live in the app.
    static var postHogAPIKey: String? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "PostHogAPIKey") as? String else { return nil }
        let key = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, !key.contains("$(") else { return nil }
        return key
    }

    /// `PostHogHost` from Info.plist, defaulting to PostHog's US cloud.
    static var postHogHost: String {
        let raw = (Bundle.main.object(forInfoDictionaryKey: "PostHogHost") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard raw.hasPrefix("https://"), !raw.contains("$(") else { return "https://us.i.posthog.com" }
        return raw
    }

    /// Tags every event so one PostHog project can hold both apps' funnels.
    static let appPropertyKey = "app"
    static let appPropertyValue = "take_it_captive"
    /// "en" or "es" on every event.
    static let languagePropertyKey = "language"

    /// Spec ("Localization", "Analytics"): every event carries the language,
    /// so the funnel reads per language. An event's own value (the language
    /// the answer was written in) wins over the phone's.
    static func withLanguage(_ properties: [String: String]) -> [String: String] {
        var tagged = properties
        if tagged[languagePropertyKey] == nil {
            tagged[languagePropertyKey] = AppLanguage.current().rawValue
        }
        return tagged
    }
}

/// Writes the event name and its properties to the unified log. Never the
/// thought: `AnalyticsEvent` cannot carry it.
struct LoggingAnalytics: AnalyticsTracking {
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "TakeItCaptive", category: "analytics")

    func track(_ event: AnalyticsEvent) {
        let properties = AnalyticsService.withLanguage(event.properties)
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")
        logger.info("\(event.name, privacy: .public) \(properties, privacy: .public)")
    }
}

/// Sends each event to several sinks.
struct MultiAnalytics: AnalyticsTracking {
    let sinks: [AnalyticsTracking]

    func track(_ event: AnalyticsEvent) {
        for sink in sinks { sink.track(event) }
    }
}

#if canImport(PostHog)
/// PostHog, configured for privacy: anonymous ids by default, no location
/// (GeoIP lookup off on every event), no session replay, no autocaptured
/// screens, text inputs masked should replay ever be turned on.
final class PostHogAnalytics: AnalyticsTracking, @unchecked Sendable {

    init(apiKey: String, host: String = "https://us.i.posthog.com") {
        // Same setup as SpeakLife's PostHogAnalyticsProvider.
        let config = PostHogConfig(projectToken: apiKey, host: host)
        config.captureScreenViews = false
        config.captureApplicationLifecycleEvents = false
        config.sessionReplay = false
        config.sessionReplayConfig.maskAllTextInputs = true
        config.sessionReplayConfig.maskAllImages = true
        PostHogSDK.shared.setup(config)
        // No location: skip PostHog's GeoIP lookup on every event, including
        // any the SDK sends itself. Not declared in the privacy manifest.
        PostHogSDK.shared.register(AnalyticsPrivacy.properties)
    }

    func track(_ event: AnalyticsEvent) {
        var properties: [String: Any] = [:]
        for (key, value) in AnalyticsService.withLanguage(event.properties) { properties[key] = value }
        properties[AnalyticsService.appPropertyKey] = AnalyticsService.appPropertyValue
        for (key, value) in AnalyticsPrivacy.properties { properties[key] = value }
        PostHogSDK.shared.capture(event.name, properties: properties)
    }
}
#endif
