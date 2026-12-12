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
        ScrollView {
            VStack(spacing: 0) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 28, weight: .regular))
                    .foregroundColor(Theme.Colors.gold)
                    .padding(.top, Theme.Space.xxl)
                    .accessibilityHidden(true)

                VStack(spacing: Theme.Space.s) {
                    Text(CrisisScreenText.headline)
                        .themeText(.title)
                        .foregroundColor(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(CrisisScreenText.subhead)
                        .themeText(.body)
                        .foregroundColor(Theme.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.Space.l)

                // The help comes first, large and plain.
                VStack(spacing: Theme.Space.s) {
                    helpButton(CrisisScreenText.call988, systemImage: "phone.fill",
                               url: CrisisLinks.call988, prominent: true,
                               hint: CrisisScreenText.call988Hint)
                    helpButton(CrisisScreenText.text988, systemImage: "message.fill",
                               url: isSpanish ? CrisisLinks.text988Spanish : CrisisLinks.text988,
                               prominent: true,
                               hint: CrisisScreenText.text988Hint)
                    helpButton(CrisisScreenText.call911, systemImage: "staroflife.fill",
                               url: CrisisLinks.call911, prominent: false,
                               hint: CrisisScreenText.call911Hint)
                }
                .padding(.top, Theme.Space.xl)

                Text(CrisisScreenText.lifelineNote)
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Theme.Space.m)

                if isSpanish {
                    // 988 in Spanish: call and press 2, or text AYUDA.
                    Text(CrisisScreenText.spanishLifelineNote)
                        .themeText(.caption)
                        .foregroundColor(Theme.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, Theme.Space.xs)
                }

                // Comfort verse: below the buttons, never instead of them.
                VStack(spacing: Theme.Space.s) {
                    Text(comfortVerse.text)
                        .themeText(.verse)
                        .foregroundColor(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                    Text(comfortVerse.reference)
                        .themeText(.eyebrow)
                        .foregroundColor(Theme.Colors.muted)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.Space.xxl)
                .accessibilityElement(children: .combine)

                QuietButton(title: closeTitle, style: .plain, action: close)
                    .accessibilityLabel(closeTitle)
                    .padding(.top, Theme.Space.xl)
                    .padding(.bottom, Theme.Space.screenBottom)
            }
            .padding(.horizontal, Theme.Space.screen)
        }
        .background {
            // The canvas, held still: no grain, no gold, and no drifting
            // light, so nothing on this screen moves but the person's thumb.
            PremiumBackground(glow: 0, grain: false)
                .transaction { transaction in
                    transaction.animation = nil
                    transaction.disablesAnimations = true
                }
        }
        .preferredColorScheme(.dark)
    }

    /// A large, plain help button. Solid gold (no shimmer, no glow) for the
    /// lifeline, glass for the emergency number.
    private func helpButton(_ title: String, systemImage: String, url: URL,
                            prominent: Bool, hint: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
        return Button {
            openURL(url)
        } label: {
            HStack(spacing: Theme.Space.s) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .semibold))
                    .accessibilityHidden(true)
                Text(title)
                    .themeText(prominent ? ThemeTextStyle.headline : ThemeTextStyle.button)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundColor(prominent ? Theme.Colors.ink : Theme.Colors.textPrimary)
            .padding(.horizontal, Theme.Space.m)
            .padding(.vertical, Theme.Space.m)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background {
                if prominent {
                    shape.fill(Theme.Colors.gold)
                }
            }
            .contentShape(shape)
            .modifier(CrisisGlassIfQuiet(prominent: prominent, cornerRadius: Theme.Radius.medium))
        }
        .buttonStyle(GoldPressStyle(scale: 0.98, haptic: .selection))
        .accessibilityLabel(title)
        .accessibilityHint(hint)
    }

    /// The phone's language decides the lifeline's Spanish options.
    private var isSpanish: Bool { AppLanguage.current() == .es }

    /// Psalm 34:18 from the bundled public-domain Bible in the user's
    /// language (BSB or RV1909), with the same verse copied from it as a
    /// fallback so the verse never goes blank.
    private var comfortVerse: (text: String, reference: String) {
        let verse = BundledVerse(CrisisScreenText.verse)
        if !verse.text.isEmpty {
            return (verse.text, verse.citation)
        }
        return isSpanish
            ? (CrisisScreenText.verseTextSpanish, CrisisScreenText.verseReferenceSpanish)
            : (CrisisScreenText.verseText, CrisisScreenText.verseReference)
    }

    private func close() {
        if let onClose {
            onClose()
        } else {
            router.cover = nil
        }
    }
}

/// Glass behind the quieter help button only; the gold ones stay solid.
private struct CrisisGlassIfQuiet: ViewModifier {
    let prominent: Bool
    let cornerRadius: CGFloat

    @ViewBuilder
    func body(content: Content) -> some View {
        if prominent {
            content
        } else {
            content.premiumGlass(cornerRadius: cornerRadius)
        }
    }
}

/// Crisis screen copy. Kept here on purpose (not in CaptiveCore's
/// `CrisisCopy`) so this screen never depends on another module's strings.
enum CrisisScreenText {
    static let headline = String(localized: "You don't have to carry this alone.")
    static let subhead = String(localized: "Talk to someone right now.")
    static let call988 = String(localized: "Call 988")
    static let call988Hint = String(localized: "Calls the 988 Suicide and Crisis Lifeline.")
    static let text988 = String(localized: "Text 988")
    static let text988Hint = String(localized: "Opens Messages to text the 988 Suicide and Crisis Lifeline.")
    static let call911 = String(localized: "Call 911 in an emergency")
    static let call911Hint = String(localized: "Calls emergency services.")
    static let lifelineNote = String(localized: "988 is the Suicide and Crisis Lifeline in the US. It's free, confidential and open 24 hours a day.")
    /// Shown only when the app runs in Spanish. TODO(safety-es): native review.
    static let spanishLifelineNote = String(localized: "For help in Spanish, call 988 and press 2, or text AYUDA to 988.")
    static let backToHome = String(localized: "Back to home")
    static let close = String(localized: "Close")

    /// Psalm 34:18, looked up in the bundled Bible for the user's language.
    static let verse = ScriptureRef.psalm34v18
    /// The bundled Bibles' own wording (BSB and RV1909), used only if the
    /// bundled file cannot be read. Scripture, so not in the String Catalog.
    static let verseText = "The LORD is near to the brokenhearted; He saves the contrite in spirit."
    static let verseReference = "Psalm 34:18 \u{00B7} BSB"
    static let verseTextSpanish = "Cercano está Jehová á los quebrantados de corazón; y salvará á los contritos de espíritu."
    static let verseReferenceSpanish = "Salmos 34:18 \u{00B7} RV1909"
}

/// Crisis phone and text links.
enum CrisisLinks {
    static let call988 = CrisisCopy.callLifelineURL
    static let text988 = CrisisCopy.textLifelineURL
    /// Opens Messages to 988 with AYUDA typed, which reaches a Spanish
    /// speaker.
    static let text988Spanish = CrisisCopy.textLifelineSpanishURL
    static let call911 = CrisisCopy.emergencyURL
}

#Preview {
    CrisisView()
        .environmentObject(AppRouter())
}
