import Combine
import Foundation
import os
import CaptiveCore

/// `UserSettings` saved as one JSON blob in `UserDefaults`.
///
/// Thread safety: `settings` may be read from any thread (CaptureService reads
/// it off the main actor), so the value sits behind a lock rather than in a
/// `@Published` property, whose storage is not safe to read off main while
/// main writes. SwiftUI still sees every change: `update` runs on the main
/// thread and sends `objectWillChange` first. Combine users can subscribe to
/// `settingsPublisher` (it plays the role `$settings` would). A write made
/// from another thread hops to main synchronously, so the new value is
/// visible when `update` returns.
///
/// TODO(sync): the spec puts settings in Core Data + CloudKit too. Settings
/// are device-local for v1; move them to NSUbiquitousKeyValueStore or a
/// CloudKit-backed entity if users ask for them to follow a new phone.
final class UserDefaultsSettingsStore: SettingsStoring, ObservableObject, @unchecked Sendable {
    // @unchecked Sendable: `stored` is guarded by `lock`, the subject is only
    // sent to on the main thread, and `UserDefaults` is thread-safe.

    static let defaultsKey = "takeitcaptive.userSettings.v1"

    /// The current settings. Safe to read from any thread.
    var settings: UserSettings {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }

    /// Emits the current value on subscribe, then every change, on main.
    var settingsPublisher: AnyPublisher<UserSettings, Never> {
        subject.eraseToAnyPublisher()
    }

    private var stored: UserSettings
    private let lock = NSLock()
    private let subject: CurrentValueSubject<UserSettings, Never>
    private let defaults: UserDefaults
    private static let logger = Logger(subsystem: "com.franchiz.takeitcaptive", category: "settings")

    /// - Parameter defaults: pass a suite (`UserDefaults(suiteName:)`) in tests
    ///   and previews so they never touch the real settings.
    init(defaults: UserDefaults = .standard) {
        let initial = UserDefaultsSettingsStore.load(from: defaults) ?? UserSettings()
        self.defaults = defaults
        self.stored = initial
        self.subject = CurrentValueSubject(initial)
    }

    func update(_ change: (inout UserSettings) -> Void) {
        if Thread.isMainThread {
            apply(change)
        } else {
            DispatchQueue.main.sync {
                apply(change)
            }
        }
    }

    private func apply(_ change: (inout UserSettings) -> Void) {
        var next = settings
        change(&next)
        next.remindersPerDay = min(max(next.remindersPerDay, UserSettings.remindersPerDayRange.lowerBound),
                                   UserSettings.remindersPerDayRange.upperBound)
        next.hardestHour = UserDefaultsSettingsStore.clampHour(next.hardestHour)
        next.wakeHour = UserDefaultsSettingsStore.clampHour(next.wakeHour)
        next.sleepHour = UserDefaultsSettingsStore.clampHour(next.sleepHour)
        guard next != settings else { return }
        objectWillChange.send()
        lock.lock()
        stored = next
        lock.unlock()
        save(next)
        subject.send(next)
    }

    private func save(_ value: UserSettings) {
        do {
            let data = try JSONEncoder().encode(value)
            defaults.set(data, forKey: UserDefaultsSettingsStore.defaultsKey)
        } catch {
            UserDefaultsSettingsStore.logger.error("Encoding settings failed")
        }
    }

    private static func load(from defaults: UserDefaults) -> UserSettings? {
        guard let data = defaults.data(forKey: defaultsKey) else { return nil }
        do {
            return try JSONDecoder().decode(UserSettings.self, from: data)
        } catch {
            // TODO(settings-migration): `UserSettings` uses synthesized
            // Codable, so adding a non-optional field makes old JSON fail to
            // decode. Give new fields a custom `init(from:)` with defaults
            // before shipping such a change. Until then, fall back to defaults
            // without overwriting the saved blob (it is only replaced on the
            // next `update`).
            logger.error("Decoding settings failed; using defaults")
            return nil
        }
    }

    private static func clampHour(_ hour: Int) -> Int {
        min(max(hour, 0), 23)
    }
}
