import SwiftUI
import CaptiveCore

/// The bridge into SpeakLife. Shown after the 3rd and 10th capture (see
/// `BridgePolicy`) as a full card, and permanently as the top row of Settings
/// in a compact row style. Tapping it tracks `speaklife_bridge_tapped` and
/// opens SpeakLife or its App Store page.
struct SpeakLifeBridgeCard: View {
    let placement: BridgePlacement

    @EnvironmentObject private var env: AppEnvironment

    @ScaledMetric(relativeTo: .headline) private var iconSize: CGFloat = 52
    @ScaledMetric(relativeTo: .footnote) private var arrowSize: CGFloat = 32

    init(placement: BridgePlacement) {
        self.placement = placement
    }

    var body: some View {
        Button {
            // The confirm haptic lands on touch-down, from the press style.
            SpeakLifeOpener.open(placement: placement, analytics: env.analytics)
        } label: {
            if placement == .settings {
                settingsRow
            } else {
                card
            }
        }
        .buttonStyle(GoldPressStyle(scale: 0.98, haptic: .confirm))
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("Opens SpeakLife, or its App Store page if it isn't installed.")
    }

    // MARK: - Styles

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
    }

    /// Settings: the featured card at the top. Icon, "Get SpeakLife", one
    /// line, and a gold arrow.
    private var settingsRow: some View {
        HStack(spacing: Theme.Space.m) {
            icon
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text(BridgeCopy.settingsTitle)
                    .themeText(.headline)
                    .foregroundColor(Theme.Colors.textPrimary)
                Text(BridgeCopy.settingsLine)
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Space.xs)
            Image(systemName: "arrow.up.right")
                .font(Theme.Fonts.ui(13, weight: .bold))
                .foregroundColor(Theme.Colors.ink)
                .frame(width: arrowSize, height: arrowSize)
                .background(Circle().fill(Theme.Gradients.goldFill))
                .shadow(color: Theme.Colors.goldDeep.opacity(0.4), radius: 8, y: 3)
                .accessibilityHidden(true)
        }
        .padding(Theme.Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .goldAccentGlass(shape: shape)
        .contentShape(shape)
    }

    /// After a capture: a glass card with a gold call to action.
    private var card: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            HStack(alignment: .top, spacing: Theme.Space.m) {
                icon
                Text(BridgeCopy.cardLine)
                    .themeText(.bodyEmphasis)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            HStack {
                Spacer()
                HStack(spacing: Theme.Space.xs) {
                    Text(BridgeCopy.cardAction)
                        .themeText(.callout)
                    Image(systemName: "arrow.up.right")
                        .font(Theme.Fonts.ui(12, weight: .bold))
                        .accessibilityHidden(true)
                }
                .foregroundColor(Theme.Colors.ink)
                .padding(.horizontal, Theme.Space.m + Theme.Space.xxs)
                .frame(minHeight: Theme.Space.tapTarget)
                .background(Capsule().fill(Theme.Gradients.goldFill))
                .shadow(color: Theme.Colors.goldDeep.opacity(0.35), radius: 12, y: 5)
            }
        }
        .padding(Theme.Space.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .goldAccentGlass(shape: shape)
        .contentShape(shape)
    }

    /// TODO(assets): add SpeakLife's app icon to the "SpeakLifeIcon" image set
    /// in Assets.xcassets. Until then the gold-on-navy tile shows alone.
    private var icon: some View {
        let tile = RoundedRectangle(cornerRadius: iconSize * 0.225, style: .continuous)
        return ZStack {
            tile.fill(Theme.Gradients.card)
            Image(systemName: "text.bubble.fill")
                .font(.system(size: iconSize * 0.42))
                .foregroundStyle(Theme.Gradients.goldFill)
            Image("SpeakLifeIcon")
                .resizable()
                .scaledToFill()
        }
        .frame(width: iconSize, height: iconSize)
        .clipShape(tile)
        .overlay {
            tile.strokeBorder(Theme.Gradients.cardEdge, lineWidth: 1)
        }
        .shadow(color: Theme.Colors.nightDeep.opacity(0.5), radius: 8, y: 4)
        .accessibilityHidden(true)
    }

    private var accessibilityText: String {
        placement == .settings
            ? BridgeCopy.settingsTitle + ". " + BridgeCopy.settingsLine
            : BridgeCopy.cardLine
    }
}

private extension View {
    /// Glass with a faint gold wash, a gold hairline and a soft gold glow.
    func goldAccentGlass(shape: RoundedRectangle) -> some View {
        self
            .premiumGlass(cornerRadius: Theme.Radius.large, tint: Theme.Colors.gold.opacity(0.08))
            .overlay {
                shape.strokeBorder(Theme.Gradients.goldText, lineWidth: 1)
                    .opacity(0.6)
                    .allowsHitTesting(false)
            }
            .background {
                GoldHalo(shape: shape, strength: 0.2)
            }
    }
}

/// Bridge copy, from the spec's "SpeakLife bridge" section. "SpeakLife" is
/// the app's name and stays as it is in every language.
private enum BridgeCopy {
    static var cardLine: String { String(localized: "Want a full morning routine of declarations? Get SpeakLife.") }
    static var cardAction: String { String(localized: "Get SpeakLife") }
    static var settingsTitle: String { String(localized: "Get SpeakLife") }
    static var settingsLine: String { String(localized: "A full morning routine of declarations") }
}
