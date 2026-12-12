import Foundation

/// A random UUID made on first use and kept in UserDefaults, sent to the
/// answer proxy only so it can rate-limit per device. It is not the vendor id,
/// not the advertising id and not tied to any account; deleting the app
/// clears it. The proxy stores only a hash of it, in a counter that expires.
enum AnonymousDeviceID {

    static let defaultsKey = "answerProxy.anonymousDeviceID"

    static func current(defaults: UserDefaults = .standard) -> String {
        if let existing = defaults.string(forKey: defaultsKey), UUID(uuidString: existing) != nil {
            return existing
        }
        let fresh = UUID().uuidString
        defaults.set(fresh, forKey: defaultsKey)
        return fresh
    }
}
