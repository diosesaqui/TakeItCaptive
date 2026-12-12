import Foundation

/// On-device speech-to-text for the Home mic. The audio is never stored.
@MainActor
protocol SpeechTranscribing: AnyObject {
    /// Asks for microphone and speech recognition permission.
    func requestAuthorization() async -> Bool
    /// Starts listening. `onPartial` receives the running transcript.
    func start(onPartial: @escaping (String) -> Void) throws
    /// Stops listening and returns the final transcript.
    func stop() -> String
    var isAvailable: Bool { get }
}
