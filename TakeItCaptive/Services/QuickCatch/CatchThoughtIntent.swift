import AppIntents
import CaptiveCore

/// "Catch a thought": Siri, the Shortcuts app or the Action button. Asks
/// for the thought, runs the on-device crisis check, and saves it to the
/// Quick Catch Inbox without opening the app. Catching is free.
struct CatchThoughtIntent: AppIntent {
    static let title: LocalizedStringResource = "Catch a thought"
    static let description: IntentDescription? = IntentDescription("Catches a thought in a few seconds, so you can answer it later in Take It Captive.")
    static let openAppWhenRun = false

    @Parameter(title: "Thought",
               requestValueDialog: IntentDialog("What thought is trying to get in?"))
    var thought: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        // Analytics is sent by the app on its next open (`reported: false`),
        // so this runs without starting PostHog.
        switch QuickCatchStore.shared.catchThought(thought, entry: .shortcut, safety: SafetyService(),
                                                   reported: false) {
        case .caught:
            return .result(dialog: "Caught. Answer it at your next check-in.")
        case .crisis:
            return .result(dialog: "You don't have to carry this alone. Call or text 988, the Suicide and Crisis Lifeline. In an emergency, call 911.")
        case .empty:
            return .result(dialog: "Nothing was caught. Try again when the thought comes.")
        }
    }
}

/// Puts "Catch a thought" in Siri, Spotlight, the Shortcuts app and the
/// Action button's list, with no setup.
struct TakeItCaptiveShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CatchThoughtIntent(),
                    phrases: [
                        "Catch a thought in \(.applicationName)",
                        "Take a thought captive in \(.applicationName)",
                    ],
                    shortTitle: "Catch a thought",
                    systemImageName: "bolt.shield.fill")
    }
}
