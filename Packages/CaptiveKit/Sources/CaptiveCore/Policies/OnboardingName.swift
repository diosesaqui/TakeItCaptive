import Foundation

/// The optional first name from onboarding. Leaving it empty is a normal
/// answer: Continue always works, and copy that would use the name falls
/// back to a line written without one.
public enum OnboardingName {
    /// The name to save and greet with, trimmed, or nil when there is none
    /// (empty, or only spaces and line breaks).
    public static func given(_ typed: String) -> String? {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// `named` with the name when there is one, otherwise `unnamed`. Keeps a
    /// blank name from ever reaching a line like "Hi, ."
    public static func line(_ typed: String, named: (String) -> String, unnamed: @autoclosure () -> String) -> String {
        given(typed).map(named) ?? unnamed()
    }
}
