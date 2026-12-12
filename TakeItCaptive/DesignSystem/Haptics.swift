//
//  Haptics.swift
//  TakeItCaptive
//
//  The haptics set from SpeakLife's inheritance onboarding (InheritHaptics)
//  and PremiumHaptics, in one place:
//    tick()    a soft tick while text types out or a number rolls
//    soft()    a choice, a page turn
//    firm()    a button press, the counter landing on the Captured screen
//    heavy()   the logo locking, the declaration spoken
//    success() a purchase, the review screen finishing
//
//  Callable from any context: the generators live on the main actor and a
//  call from elsewhere hops there. Respects the `hapticsEnabled` default
//  (true when unset), the same key SpeakLife reads.
//

import UIKit

enum Haptics {
    static let enabledKey = "hapticsEnabled"

    /// Warms the generators before a burst (typing, a rolling counter).
    static func prepare() { perform { $0.prepare() } }

    /// One character group appearing, or one step of a rolling number.
    static func tick() { perform { $0.tick() } }

    /// A choice or a page turn.
    static func soft() { perform { $0.soft() } }

    /// A press or a landing.
    static func firm() { perform { $0.firm() } }

    /// The lock, the moment of weight. Followed by a soft echo.
    static func heavy() { perform { $0.heavy() } }

    static func success() { perform { $0.success() } }

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }

    private static func perform(_ body: @escaping @MainActor @Sendable (HapticGenerators) -> Void) {
        guard isEnabled else { return }
        if Thread.isMainThread {
            MainActor.assumeIsolated { body(HapticGenerators.shared) }
        } else {
            Task { @MainActor in body(HapticGenerators.shared) }
        }
    }
}

/// The feedback generators, kept alive so `prepare()` has something to warm.
@MainActor
final class HapticGenerators {
    static let shared = HapticGenerators()

    private let softGen: UIImpactFeedbackGenerator
    private let lightGen: UIImpactFeedbackGenerator
    private let rigidGen: UIImpactFeedbackGenerator
    private let heavyGen: UIImpactFeedbackGenerator
    private let notifyGen: UINotificationFeedbackGenerator

    private init() {
        softGen = UIImpactFeedbackGenerator(style: .soft)
        lightGen = UIImpactFeedbackGenerator(style: .light)
        rigidGen = UIImpactFeedbackGenerator(style: .rigid)
        heavyGen = UIImpactFeedbackGenerator(style: .heavy)
        notifyGen = UINotificationFeedbackGenerator()
    }

    func prepare() {
        softGen.prepare()
        lightGen.prepare()
        rigidGen.prepare()
    }

    func tick() {
        softGen.impactOccurred(intensity: 0.45)
        softGen.prepare()
    }

    func soft() {
        lightGen.impactOccurred(intensity: 0.6)
        lightGen.prepare()
    }

    func firm() {
        rigidGen.impactOccurred(intensity: 0.85)
        rigidGen.prepare()
    }

    func heavy() {
        heavyGen.impactOccurred()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            self?.softGen.impactOccurred(intensity: 0.7)
        }
    }

    func success() {
        notifyGen.notificationOccurred(.success)
    }
}
