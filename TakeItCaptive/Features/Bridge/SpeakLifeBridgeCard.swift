import SwiftUI
import CaptiveCore

/// The bridge into SpeakLife. Shown after the 3rd and 10th capture (see
/// `BridgePolicy`) as a full card, and permanently as the top row of Settings
/// in a compact row style. Tapping it tracks `speaklife_bridge_tapped` and
/// opens SpeakLife or its App Store page.
struct SpeakLifeBridgeCard: View {
    let placement: BridgePlacement

    @EnvironmentObject private var env: AppEnvironment

    private let titleSize: CGFloat = 17
    private let bodySize: CGFloat = 14
    @ScaledMetric(relativeTo: .headline) private var iconSize: CGFloat = 52

    init(placement: BridgePlacement) {
        self.placement = placement
    }

    var body: some View {
        Button {
            Haptics.soft()
            SpeakLifeOpener.open(placement: placement, analytics: env.analytics)
        } label: {
            if placement == .settings {
                settingsRow
            } else {
                card
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("Opens SpeakLife, or its App Store page if it isn't installed.")
    }

    // MARK: - Styles

    /// Settings: icon, "Get SpeakLife", one line.
    private var settingsRow: some View {
        HStack(spacing: 14) {
            icon
            VStack(alignment: .leading, spacing: 2) {
                Text(BridgeCopy.settingsTitle)
                    .font(Theme.Fonts.ui(titleSize, weight: .semibold))
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(BridgeCopy.settingsLine)
                    .font(Theme.Fonts.ui(bodySize))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Image(systemName: "arrow.up.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.Colors.gold)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    /// After a capture: a raised card with a gold call to action.
    private var card: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                icon
                Text(BridgeCopy.cardLine)
                    .font(Theme.Fonts.ui(titleSize, weight: .medium))
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            HStack {
                Spacer()
                Text(BridgeCopy.cardAction)
                    .font(Theme.Fonts.ui(bodySize, weight: .semibold))
                    .foregroundStyle(Theme.Colors.ink)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.Colors.gold))
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.Colors.nightRaised)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.Colors.goldDim, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }

    /// TODO(assets): add SpeakLife's app icon to the "SpeakLifeIcon" image set
    /// in Assets.xcassets. Until then the gold-on-night tile shows alone.
    private var icon: some View {
        ZStack {
            RoundedRectangle(cornerRadius: iconSize * 0.225, style: .continuous)
                .fill(Theme.Colors.nightRaised)
            Image(systemName: "text.bubble.fill")
                .font(.system(size: iconSize * 0.42))
                .foregroundStyle(Theme.Colors.gold)
            Image("SpeakLifeIcon")
                .resizable()
                .scaledToFill()
        }
        .frame(width: iconSize, height: iconSize)
        .clipShape(RoundedRectangle(cornerRadius: iconSize * 0.225, style: .continuous))
        .accessibilityHidden(true)
    }

    private var accessibilityText: String {
        placement == .settings
            ? "\(BridgeCopy.settingsTitle). \(BridgeCopy.settingsLine)"
            : BridgeCopy.cardLine
    }
}

/// Bridge copy, from the spec's "SpeakLife bridge" section.
private enum BridgeCopy {
    static let cardLine = "Want a full morning routine of declarations? Get SpeakLife."
    static let cardAction = "Get SpeakLife"
    static let settingsTitle = "Get SpeakLife"
    static let settingsLine = "A full morning routine of declarations"
}
