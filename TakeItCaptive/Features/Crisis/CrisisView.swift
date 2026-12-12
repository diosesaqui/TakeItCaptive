import SwiftUI
import CaptiveCore

/// Shown instead of an answer when a thought shows crisis signs, and from the
/// permanent "Crisis resources" row in Settings.
///
/// Rules (spec, "Safety and crisis routing"): no counter, no paywall, no
/// upsell, no SpeakLife card. The help buttons always come first; a verse of
/// comfort may sit below them, never in place of them.
///
/// `safety_screen_shown` is tracked by `CaptureService` when it routes here, so
/// this view tracks nothing (opening it from Settings is not a safety event).
///
/// 988 (Suicide and Crisis Lifeline) is US-only.
/// TODO(intl): pick the lifeline from the device region (for example 116 123
/// in the UK and Ireland, 13 11 14 in Australia, 9-8-8 in Canada) and keep a
/// generic "call your local emergency number" line for everywhere else.
struct CrisisView: View {
    private let closeTitle: String
    private let onClose: (() -> Void)?

    @EnvironmentObject private var router: AppRouter
    @Environment(\.openURL) private var openURL

    private let headlineSize: CGFloat = 30
    private let bodySize: CGFloat = 17
    private let verseSize: CGFloat = 19
    private let smallSize: CGFloat = 13

    /// - Parameters:
    ///   - closeTitle: the dismiss button's title.
    ///   - onClose: how to dismiss. Nil (the full-screen cover case) clears
    ///     `router.cover`, which returns to Home. Settings passes its own
    ///     closure because it shows this screen as a sheet.
    init(closeTitle: String = CrisisScreenText.backToHome, onClose: (() -> Void)? = nil) {
        self.closeTitle = closeTitle
        self.onClose = onClose
    }

    var body: some View {
        ZStack {
            Theme.Colors.night.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 28) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(Theme.Colors.gold)
                        .padding(.top, 40)
                        .accessibilityHidden(true)

                    VStack(spacing: 14) {
                        Text(CrisisScreenText.headline)
                            .font(Theme.Fonts.verse(headlineSize))
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                        Text(CrisisScreenText.subhead)
                            .font(Theme.Fonts.ui(bodySize))
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: 12) {
                        helpButton(CrisisScreenText.call988, systemImage: "phone.fill",
                                   url: CrisisLinks.call988, prominent: true,
                                   hint: CrisisScreenText.call988Hint)
                        helpButton(CrisisScreenText.text988, systemImage: "message.fill",
                                   url: CrisisLinks.text988, prominent: true,
                                   hint: CrisisScreenText.text988Hint)
                        helpButton(CrisisScreenText.call911, systemImage: "staroflife.fill",
                                   url: CrisisLinks.call911, prominent: false,
                                   hint: CrisisScreenText.call911Hint)
                    }

                    Text(CrisisScreenText.lifelineNote)
                        .font(Theme.Fonts.ui(smallSize))
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    // Comfort verse: below the buttons, never instead of them.
                    VStack(spacing: 8) {
                        Text(CrisisScreenText.verseText)
                            .font(Theme.Fonts.verse(verseSize))
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .multilineTextAlignment(.center)
                        Text(CrisisScreenText.verseReference)
                            .font(Theme.Fonts.ui(smallSize))
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .accessibilityElement(children: .combine)

                    Button(action: close) {
                        Text(closeTitle)
                            .font(Theme.Fonts.ui(bodySize, weight: .medium))
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .accessibilityLabel(closeTitle)
                    .padding(.bottom, 24)
                }
                .padding(.horizontal, 24)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func helpButton(_ title: String, systemImage: String, url: URL,
                            prominent: Bool, hint: String) -> some View {
        Button {
            openURL(url)
        } label: {
            Label(title, systemImage: systemImage)
                .font(Theme.Fonts.ui(bodySize, weight: .semibold))
                .foregroundStyle(prominent ? Theme.Colors.ink : Theme.Colors.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(prominent ? Theme.Colors.gold : Theme.Colors.nightRaised)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(prominent ? Color.clear : Theme.Colors.goldDim, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(hint)
    }

    private func close() {
        if let onClose {
            onClose()
        } else {
            router.cover = nil
        }
    }
}

/// Crisis screen copy. Kept here on purpose (not in CaptiveCore's
/// `CrisisCopy`) so this screen never depends on another module's strings.
enum CrisisScreenText {
    static let headline = "You don't have to carry this alone."
    static let subhead = "Talk to someone right now."
    static let call988 = "Call 988"
    static let call988Hint = "Calls the 988 Suicide and Crisis Lifeline."
    static let text988 = "Text 988"
    static let text988Hint = "Opens Messages to text the 988 Suicide and Crisis Lifeline."
    static let call911 = "Call 911 in an emergency"
    static let call911Hint = "Calls emergency services."
    static let lifelineNote = "988 is the Suicide and Crisis Lifeline in the US. It's free, confidential and open 24 hours a day."
    static let backToHome = "Back to home"
    static let close = "Close"

    /// Psalm 34:18, as worded in SpeakLife's declarations library (v10).
    /// TODO(licensing): match the licensed translation before launch.
    static let verseText = "The LORD is close to the brokenhearted and saves those who are crushed in spirit."
    static let verseReference = "Psalm 34:18"
}

/// Crisis phone and text links.
enum CrisisLinks {
    static let call988 = URL(string: "tel:988")!
    static let text988 = URL(string: "sms:988")!
    static let call911 = URL(string: "tel:911")!
}

#Preview {
    CrisisView()
        .environmentObject(AppRouter())
}
