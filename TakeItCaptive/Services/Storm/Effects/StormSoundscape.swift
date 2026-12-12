import AVFoundation
import CaptiveCore

/// Storm mode's sound hooks. No licensed audio ships yet: these are
/// placeholders with fixed names. Drop files with exactly these names (any of
/// .caf, .m4a, .mp3 or .wav) anywhere in the app target, for example
/// `TakeItCaptive/Resources/Storm/`, and they play. A missing file plays
/// nothing.
///
///   storm_rain_loop        looping rain during the round (low volume,
///                          eases down as the storm weakens)
///   storm_thunder_steady   thunder for a steady-voice strike
///   storm_thunder_strong   thunder for a strong-voice strike
///   storm_thunder_full     the long rumble for a full-voice strike
///   storm_sunrise          the swell when the storm breaks (win)
///
/// The tap fallback ("Declare") strikes without thunder.
///
/// Mute switch: while the mic is in use the round's session is
/// `.playAndRecord`, which plays even with the switch on silent, so volumes
/// stay modest. When speech is unavailable the round runs in `.ambient`,
/// which honors the switch.
@MainActor
final class StormSoundscape {

    enum Cue: String, CaseIterable {
        case rainLoop = "storm_rain_loop"
        case thunderSteady = "storm_thunder_steady"
        case thunderStrong = "storm_thunder_strong"
        case thunderFull = "storm_thunder_full"
        case sunrise = "storm_sunrise"
    }

    static let fileExtensions = ["caf", "m4a", "mp3", "wav"]

    private var rain: AVAudioPlayer?
    private var oneShots: [AVAudioPlayer] = []
    private var rainStopTask: Task<Void, Never>?

    // MARK: - Rain

    func startRain(intensity: Double) {
        rainStopTask?.cancel()
        if let rain {
            rain.setVolume(Self.rainVolume(intensity), fadeDuration: 0.8)
            return
        }
        guard let player = Self.player(for: .rainLoop) else { return }
        player.numberOfLoops = -1
        player.volume = 0
        player.play()
        player.setVolume(Self.rainVolume(intensity), fadeDuration: 1.5)
        rain = player
    }

    func setRainIntensity(_ intensity: Double) {
        rain?.setVolume(Self.rainVolume(intensity), fadeDuration: 0.8)
    }

    func stopRain(fade: TimeInterval = 1.2) {
        guard let rain else { return }
        rain.setVolume(0, fadeDuration: fade)
        rainStopTask?.cancel()
        rainStopTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(max(fade, 0) * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            self.rain?.stop()
            self.rain = nil
        }
    }

    private static func rainVolume(_ intensity: Double) -> Float {
        Float(0.05 + 0.2 * min(max(intensity, 0), 1))
    }

    // MARK: - One-shots

    func thunder(for band: LoudnessBand) {
        switch band {
        case .tap: return
        case .steady: play(.thunderSteady, volume: 0.5)
        case .strong: play(.thunderStrong, volume: 0.65)
        case .full: play(.thunderFull, volume: 0.8)
        }
    }

    func sunrise() {
        play(.sunrise, volume: 0.6)
    }

    func stopAll() {
        rainStopTask?.cancel()
        rainStopTask = nil
        rain?.stop()
        rain = nil
        for player in oneShots {
            player.stop()
        }
        oneShots.removeAll()
    }

    private func play(_ cue: Cue, volume: Float) {
        oneShots.removeAll { !$0.isPlaying }
        guard let player = Self.player(for: cue) else { return }
        player.volume = volume
        player.play()
        oneShots.append(player)
    }

    // MARK: - Files

    static func url(for cue: Cue, bundle: Bundle = .main) -> URL? {
        for ext in fileExtensions {
            if let url = bundle.url(forResource: cue.rawValue, withExtension: ext)
                ?? bundle.url(forResource: cue.rawValue, withExtension: ext, subdirectory: "Storm") {
                return url
            }
        }
        return nil
    }

    private static func player(for cue: Cue) -> AVAudioPlayer? {
        guard let url = url(for: cue), let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        player.prepareToPlay()
        return player
    }
}
