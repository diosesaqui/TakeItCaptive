import SwiftUI
import CaptiveCore

/// Asked once when someone comes back on a new day: what storm are they
/// facing today? They name it (subscribers), pick one, or face the last one
/// again with new declarations.
struct StormTodayView: View {

    let storms: [StormCategory]
    let name: (StormCategory) -> String
    let lastName: String
    /// True when Claude can write a storm for their own words.
    let canName: Bool
    let onPick: (StormCategory) -> Void
    let onName: (String) -> Void
    let onSameAsLast: () -> Void
    let onClose: () -> Void

    @State private var text = ""
    @FocusState private var fieldFocused: Bool

    private var words: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                closeButton
                Text("What storm are you facing today?")
                    .themeText(.title)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("It's a new day. Choose your storm and speak to it.")
                    .themeText(.body)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if canName { nameIt }

                GlassButton(title: String(localized: "Same as last time: \(lastName)"),
                            systemImage: "arrow.counterclockwise", action: onSameAsLast)

                ForEach(storms, id: \.self) { category in
                    GlassButton(title: name(category), systemImage: "cloud.bolt.fill") { onPick(category) }
                }

                QuietButton(title: String(localized: "Not now"), action: onClose)
                    .padding(.top, Theme.Space.s)
            }
            .padding(Theme.Space.screen)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    /// At the top too: "Not now" is below the list, off most screens.
    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Theme.Colors.textPrimary)
                .frame(width: Theme.Space.tapTarget, height: Theme.Space.tapTarget)
                .contentShape(Circle())
                .premiumGlass(in: Circle(), interactive: true)
        }
        .buttonStyle(GoldPressStyle(scale: 0.92, haptic: .selection))
        .accessibilityLabel(Text("Close"))
    }

    private var nameIt: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            TextField("", text: $text,
                      prompt: Text("Name it in your own words").foregroundColor(Theme.Colors.muted),
                      axis: .vertical)
                .lineLimit(1...4)
                .focused($fieldFocused)
                .glassField(isFocused: fieldFocused)
                .accessibilityLabel(Text("Name it in your own words"))
            Text("Your words are sent to write your storm, then forgotten. They're never stored on our server.")
                .themeText(.caption)
                .foregroundColor(Theme.Colors.muted)
                .fixedSize(horizontal: false, vertical: true)
            GoldButton(title: String(localized: "Face this storm")) {
                fieldFocused = false
                onName(words)
            }
            .disabled(words.isEmpty)
        }
    }
}
