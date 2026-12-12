import Foundation

/// What every analytics event carries so the analytics service stores no
/// location. PostHog otherwise looks up each event's IP address and saves an
/// approximate location (city, ZIP). The app's privacy manifest declares no
/// location, so the lookup is turned off on every event.
public enum AnalyticsPrivacy {
    /// PostHog's per-event switch that skips the GeoIP lookup.
    public static let geoIPDisableKey = "$geoip_disable"

    /// Added to every event and registered as a super property.
    public static let properties: [String: Bool] = [geoIPDisableKey: true]
}
