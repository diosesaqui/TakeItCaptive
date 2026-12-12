//
//  Haptics.swift
//  TakeItCaptive
//
//  The app's haptic vocabulary. Each moment has one word; use that word,
//  not a raw generator, so the app feels the same everywhere.
//
//    selection()  light tick: typing in a field, toggling a chip or a switch,
//                 a picker or segmented control changing.
//    confirm()    medium press: a primary button (GoldButton fires it for you
//                 on touch-down), picking a single-choice answer.
//    capture()    heavy hit, then success: the moment a thought is taken
//                 captive (the declaration spoken, the mark locking). Once
//                 per capture, never in a loop.
//    warning()    the warning pattern: a failed save, mic permission missing,
//                 a recording too short to count.
//
//  Older words, still used by the components:
//    tick()       a very soft tick while text types out or a number rolls
//    soft()       a light choice, a page turn, a secondary button
//    firm()       a firm landing: the counter settling
//    heavy()      a heavy hit with a soft echo (capture() without the success)
//    success()    a purchase going through, the review finishing
//    prepare()    warm the generators just before a burst (typing, counter)
//
//  Haptics never fire while the app is in the background, and never when
//  the person has turned them off: `Haptics.isEnabled` is the hook for a
//  Settings toggle (stored under "hapticsEnabled", the key SpeakLife reads;
//  true when unset). Callable from any thread: the generators live on the
//  main actor and a call from elsewhere hops there.
//

import UIKit

enum Haptics {
    static let enabledKey = "hapticsEnabled"

    /// The person's choice. Bind a Settings toggle to this.
    static var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    // MARK: Vocabulary

    /// A light tick: typing, chips, toggles, pickers.
    static func selection() { perform { $0.selection() } }

    /// A medium press: primary buttons, a single-choice answer.
    static func confirm() { perform { $0.confirm() } }

    /// The capture: a heavy hit, then the success pattern.
    static func capture() { perform { $0.capture() } }

    /// Something did not work.
    static func warning() { perform { $0.warning() } }

    // MARK: Older words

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

    private static func perform(_ body: @escaping @MainActor @Sendable (HapticGenerators) -> Void) {
        guard isEnabled else { return }
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                let generators = HapticGenerators.shared
                guard generators.canPlay else { return }
                body(generators)
            }
        } else {
            Task { @MainActor in
                let generators = HapticGenerators.shared
                guard generators.canPlay else { return }
                body(generators)
            }
        }
    }
}

/// The feedback generators, created once and kept prepared so the first
/// tap of a burst lands on time.
@MainActor
final class HapticGenerators {
    static let shared = HapticGenerators()

    private let softGen: UIImpactFeedbackGenerator
    private let lightGen: UIImpactFeedbackGenerator
    private let mediumGen: UIImpactFeedbackGenerator
    private let rigidGen: UIImpactFeedbackGenerator
    private let heavyGen: UIImpactFeedbackGenerator
    private let selectionGen: UISelectionFeedbackGenerator
    private let notifyGen: UINotificationFeedbackGenerator

    private init() {
        softGen = UIImpactFeedbackGenerator(style: .soft)
        lightGen = UIImpactFeedbackGenerator(style: .light)
        mediumGen = UIImpactFeedbackGenerator(style: .medium)
        rigidGen = UIImpactFeedbackGenerator(style: .rigid)
        heavyGen = UIImpactFeedbackGenerator(style: .heavy)
        selectionGen = UISelectionFeedbackGenerator()
        notifyGen = UINotificationFeedbackGenerator()
    }

    /// Only while the app is in the foreground.
    var canPlay: Bool {
        UIApplication.shared.applicationState != .background
    }

    func prepare() {
        softGen.prepare()
        lightGen.prepare()
        mediumGen.prepare()
        rigidGen.prepare()
        selectionGen.prepare()
    }

    // MARK: Vocabulary

    func selection() {
        selectionGen.selectionChanged()
        selectionGen.prepare()
    }

    func confirm() {
        mediumGen.impactOccurred(intensity: 0.9)
        mediumGen.prepare()
    }

    func capture() {
        heavyGen.impactOccurred()
        notifyGen.prepare()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 140_000_000)
            guard let self, self.canPlay, Haptics.isEnabled else { return }
            self.notifyGen.notificationOccurred(.success)
        }
    }

    func warning() {
        notifyGen.notificationOccurred(.warning)
        notifyGen.prepare()
    }

    // MARK: Older words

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
            guard let self, self.canPlay, Haptics.isEnabled else { return }
            self.softGen.impactOccurred(intensity: 0.7)
        }
    }

    func success() {
        notifyGen.notificationOccurred(.success)
        notifyGen.prepare()
    }
}
