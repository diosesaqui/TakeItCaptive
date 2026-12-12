import SwiftUI
import CaptiveCore

/// The card to speak: the declaration large in gold, its verse and
/// "reference · translation" small, on glass.
struct StormDeclarationCard: View {
    let card: StormCard

    init(card: StormCard) {
        self.card = card
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            ThemeEyebrow(String(localized: "Speak to it"))

            Text(card.declaration)
                .themeText(.declaration)
                .foregroundStyle(Theme.Gradients.goldText)
                .multilineTextAlignment(.leading)
                .lineLimit(5)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)

            Text(card.verseText)
                .font(Theme.Fonts.verse(15))
                .foregroundColor(Theme.Colors.textSecondary)
                .lineLimit(3)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.Space.xxs)

            Text(verbatim: "\(card.referenceDisplay) \u{00B7} \(card.translation)")
                .themeText(.caption)
                .foregroundColor(Theme.Colors.muted)
        }
        .padding(Theme.Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .premiumGlass(cornerRadius: Theme.Radius.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Declare: \(card.declaration)"))
        .accessibilityValue(Text(verbatim: "\(card.verseText) \(card.referenceDisplay), \(card.translation)"))
    }
}
