import SwiftUI

/// The image a player shares after breaking a storm, rendered with
/// `ImageRenderer` at 3x (1080 x 1350, a 4:5 post). Plain gradients only:
/// glass and materials do not render off screen.
///
/// Localization: "I spoke to my storm: %@. %lld lies silenced." needs a
/// plural variant on its count in the String Catalog ("1 lie silenced").
struct StormShareCard: View {
    let stormName: String
    let liesSilenced: Int
    let score: Int

    static let size = CGSize(width: 360, height: 450)

    init(stormName: String, liesSilenced: Int, score: Int) {
        self.stormName = stormName
        self.liesSilenced = liesSilenced
        self.score = score
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.Colors.navy, Theme.Colors.night, Theme.Colors.nightDeep],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Theme.Colors.bubbleGold.opacity(0.55),
                                    Theme.Colors.goldDeep.opacity(0.18),
                                    Color.clear],
                           center: .top, startRadius: 0, endRadius: 330)

            VStack(spacing: 18) {
                Image(systemName: "sun.horizon.fill")
                    .font(.system(size: 52, weight: .regular))
                    .foregroundStyle(Theme.Gradients.goldFill)
                    .shadow(color: Theme.Colors.gold.opacity(0.5), radius: 18)

                Text("I spoke to my storm: \(stormName). \(liesSilenced) lies silenced.",
                     comment: "Share card. The storm's name, then the number of lies struck. Needs a plural variant on the number.")
                    .font(Theme.Fonts.display(27))
                    .foregroundStyle(Theme.Gradients.goldText)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                Text(verbatim: score.formatted())
                    .font(Theme.Fonts.ui(22, weight: .semibold).monospacedDigit())
                    .foregroundColor(Theme.Colors.textPrimary)

                Spacer(minLength: 0)

                Text(verbatim: "Take It Captive")
                    .font(Theme.Fonts.ui(13, weight: .semibold))
                    .tracking(1.6)
                    .foregroundColor(Theme.Colors.textSecondary)
            }
            .padding(.horizontal, 30)
            .padding(.top, 48)
            .padding(.bottom, 26)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .environment(\.dynamicTypeSize, .large)
        .environment(\.colorScheme, .dark)
    }
}
