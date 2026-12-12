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
                               url: CrisisLinks.text988, prominent: true,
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

                // Comfort verse: below the buttons, never instead of them.
                VStack(spacing: Theme.Space.s) {
                    Text(CrisisScreenText.verseText)
                        .themeText(.verse)
                        .foregroundColor(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                    Text(CrisisScreenText.verseReference)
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
