import CoreHaptics
import UIKit
import CaptiveCore

/// The haptic for each strike, sized by loudness band with Core Haptics: a
/// sharp transient hit for every band, a continuous rumble under strong and
/// full-voice strikes, longest for full. Falls back to `Haptics.heavy()` when
/// the phone has no Core Haptics. Respects `Haptics.isEnabled` and never
/// plays in the background.
///
/// The engine plays haptics only (no audio), so it never touches the round's
/// audio session.
@MainActor
final class StormStrikeHaptics {

    private var engine: CHHapticEngine?
    private var patterns: [LoudnessBand: CHHapticPattern] = [:]

    init() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            engine.playsHapticsOnly = true
            engine.isAutoShutdownEnabled = true
            var built: [LoudnessBand: CHHapticPattern] = [:]
            for band in LoudnessBand.allCases {
                built[band] = try Self.pattern(for: band)
            }
            self.engine = engine
            self.patterns = built
        } catch {
            self.engine = nil
        }
    }

    /// Warms the engine before the round so the first strike lands on time.
    func prepare() {
        try? engine?.start()
    }

    func strike(_ band: LoudnessBand) {
        guard Haptics.isEnabled, UIApplication.shared.applicationState != .background else { return }
        guard let engine, let pattern = patterns[band] else {
            Haptics.heavy()
            return
        }
        do {
            try engine.start()
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            Haptics.heavy()
        }
    }

    func stop() {
        engine?.stop(completionHandler: nil)
    }

    // MARK: - Patterns

    private static func pattern(for band: LoudnessBand) throws -> CHHapticPattern {
        switch band {
        case .tap:
            return try CHHapticPattern(events: [transient(0.55, 0.6, at: 0)], parameterCurves: [])
        case .steady:
            return try CHHapticPattern(events: [transient(1, 0.85, at: 0), transient(0.45, 0.35, at: 0.08)],
                                       parameterCurves: [])
        case .strong:
            return try CHHapticPattern(events: [transient(1, 1, at: 0),
                                                rumble(0.75, 0.2, at: 0.03, for: 0.7)],
                                       parameterCurves: [fade(at: 0.03, over: 0.7)])
        case .full:
            return try CHHapticPattern(events: [transient(1, 1, at: 0),
                                                transient(0.8, 0.6, at: 0.07),
                                                rumble(1, 0.12, at: 0.03, for: 1.5)],
                                       parameterCurves: [fade(at: 0.03, over: 1.5)])
        }
    }

    private static func transient(_ intensity: Float, _ sharpness: Float, at time: TimeInterval) -> CHHapticEvent {
        CHHapticEvent(eventType: .hapticTransient,
                      parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                                   CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)],
                      relativeTime: time)
    }

    private static func rumble(_ intensity: Float, _ sharpness: Float, at time: TimeInterval,
                               for duration: TimeInterval) -> CHHapticEvent {
        CHHapticEvent(eventType: .hapticContinuous,
                      parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                                   CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)],
                      relativeTime: time,
                      duration: duration)
    }

    /// The rumble dies away like thunder.
    private static func fade(at time: TimeInterval, over duration: TimeInterval) -> CHHapticParameterCurve {
        CHHapticParameterCurve(parameterID: .hapticIntensityControl,
                               controlPoints: [
                                   CHHapticParameterCurve.ControlPoint(relativeTime: 0, value: 1),
                                   CHHapticParameterCurve.ControlPoint(relativeTime: duration * 0.3, value: 0.75),
                                   CHHapticParameterCurve.ControlPoint(relativeTime: duration, value: 0),
                               ],
                               relativeTime: time)
    }
}
