import SwiftUI
import UIKit
import CaptiveCore

/// After a round. Navy and gold, in CapturedView's tone.
///
/// Win: a gold headline ("The storm is broken.", or for a comeback "The storm
/// had to bow. Welcome back."), the score rolling up, the strikes and the
/// speed bonus, the declarations spoken, a share card, the SpeakLife bridge
/// card when due, and Done.
/// Loss: calm, no shame. "The storm is still talking. Your words aren't
/// done." with Speak again and Done. No streak or penalty copy anywhere.
///
/// The bridge card reads `AppEnvironment` from the environment, as it does
/// everywhere else.
struct StormEndView: View {
    let result: StormRoundResult
    let cards: [StormCard]
    let showBridgeCard: Bool
    let onSpeakAgain: () -> Void
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownScore = 0
    @State private var appeared = false
    @State private var shareImage: Image?

    init(result: StormRoundResult, cards: [StormCard], showBridgeCard: Bool,
         onSpeakAgain: @escaping () -> Void, onDone: @escaping () -> Void) {
        self.result = result
        self.cards = cards
        self.showBridgeCard = showBridgeCard
        self.onSpeakAgain = onSpeakAgain
        self.onDone = onDone
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: Theme.Space.l) {
                    if result.won {
                        winContent
                    } else {
                        lossContent
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Theme.Space.screen)
                .padding(.vertical, Theme.Space.xl)
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .pinnedActions {
            actions
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            if result.won {
                StormSunriseWash(visible: appeared)
            }
        }
        .premiumBackground(glow: result.won ? 1 : 0.5)
        .task {
            await play()
        }
    }

    // MARK: - Win

    private var headline: String {
        result.isComeback
            ? String(localized: "The storm had to bow. Welcome back.")
            : String(localized: "The storm is broken.")
    }

    private var speedBonus: Int {
        result.won ? result.secondsLeft * StormRules.speedBonusPerSecond : 0
    }

    @ViewBuilder
    private var winContent: some View {
        Image(systemName: "sun.horizon.fill")
            .font(.system(size: 50, weight: .regular))
            .foregroundStyle(Theme.Gradients.goldFill)
            .shadow(color: Theme.Colors.gold.opacity(0.5), radius: 20)
            .themeAppear(appeared)
            .accessibilityHidden(true)

        VStack(spacing: Theme.Space.xs) {
            ThemeEyebrow(result.script.name)
            Text(headline)
                .themeText(.title)
                .foregroundStyle(Theme.Gradients.goldText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .themeAppear(appeared, delay: 0.15)

        VStack(spacing: Theme.Space.xxs) {
            RollingCounter(value: shownScore,
                           font: ThemeTextStyle.counter.font,
                           accessibilityText: String(localized: "Score: \(result.score)"))
                .foregroundStyle(Theme.Gradients.goldText)
                .shadow(color: Theme.Colors.gold.opacity(0.35), radius: 16)
            Text("Score")
                .themeText(.caption)
                .foregroundColor(Theme.Colors.textSecondary)
                .accessibilityHidden(true)
        }
        .themeAppear(appeared, delay: 0.3)

        HStack(spacing: Theme.Space.s) {
            statChip(title: String(localized: "Strikes"), value: result.strikes.formatted())
            statChip(title: String(localized: "Speed bonus"), value: "+\(speedBonus.formatted())")
        }
        .themeAppear(appeared, delay: 0.4)

        declarationsList
            .themeAppear(appeared, delay: 0.5)

        shareButton
            .themeAppear(appeared, delay: 0.6)

        if showBridgeCard {
            SpeakLifeBridgeCard(placement: .thirdCapture)
                .themeAppear(appeared, delay: 0.7)
        }
    }

    private func statChip(title: String, value: String) -> some View {
        VStack(spacing: Theme.Space.xxs) {
            Text(title)
                .themeText(.eyebrow)
                .foregroundColor(Theme.Colors.goldText)
            Text(verbatim: value)
                .font(Theme.Fonts.ui(17, weight: .semibold).monospacedDigit())
                .foregroundColor(Theme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Space.s)
        .padding(.horizontal, Theme.Space.xs)
        .premiumGlass(cornerRadius: Theme.Radius.medium)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(title): \(value)"))
    }

    // MARK: - Declarations

    @ViewBuilder
    private var declarationsList: some View {
        if !result.spokenDeclarations.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                ThemeEyebrow(String(localized: "You declared"))
                ForEach(Array(result.spokenDeclarations.enumerated()), id: \.offset) { _, declaration in
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
                        Image(systemName: "bolt.fill")
                            .font(Theme.Fonts.ui(13, weight: .semibold))
                            .foregroundColor(Theme.Colors.goldText)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(declaration)
                                .themeText(.bodyEmphasis)
                                .foregroundColor(Theme.Colors.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            if let reference = reference(for: declaration) {
                                Text(reference)
                                    .themeText(.caption)
                                    .foregroundColor(Theme.Colors.muted)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(Theme.Space.card)
            .frame(maxWidth: .infinity, alignment: .leading)
            .premiumGlass(cornerRadius: Theme.Radius.large)
        }
    }

    private func reference(for declaration: String) -> String? {
        guard let card = cards.first(where: { $0.declaration == declaration }) else { return nil }
        return "\(card.referenceDisplay) \u{00B7} \(card.translation)"
    }

    // MARK: - Share

    @ViewBuilder
    private var shareButton: some View {
        if let shareImage {
            ShareLink(item: shareImage,
                      message: Text("I spoke to my storm: \(result.script.name). \(result.strikes) lies silenced.",
                                    comment: "Share message. The storm's name, then the number of lies struck. Needs a plural variant on the number."),
                      preview: SharePreview(Text("My storm, broken"), image: shareImage)) {
                HStack(spacing: Theme.Space.xs) {
                    Image(systemName: "square.and.arrow.up")
                        .font(Theme.Fonts.ui(15, weight: .semibold))
                        .foregroundColor(Theme.Colors.goldText)
                        .accessibilityHidden(true)
                    Text("Share your storm")
                        .themeText(.callout)
                        .foregroundColor(Theme.Colors.textPrimary)
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: 52)
                .padding(.horizontal, Theme.Space.card)
                .contentShape(Capsule())
                .premiumGlass(in: Capsule(), interactive: true)
            }
            .buttonStyle(GoldPressStyle(scale: 0.98, haptic: .selection))
            .accessibilityHint(Text("Shares a picture of your broken storm."))
        }
    }

    // MARK: - Loss

    @ViewBuilder
    private var lossContent: some View {
        Image(systemName: "cloud.bolt.rain.fill")
            .font(.system(size: 46, weight: .regular))
            .foregroundStyle(Theme.Gradients.cloud)
            .themeAppear(appeared)
            .accessibilityHidden(true)

        VStack(spacing: Theme.Space.xs) {
            ThemeEyebrow(result.script.name)
            Text("The storm is still talking. Your words aren't done.")
                .themeText(.title)
                .foregroundColor(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .themeAppear(appeared, delay: 0.15)

        if result.strikes > 0 {
            Text("Lies silenced: \(result.strikes) of \(result.strikesNeeded)")
                .themeText(.bodyEmphasis)
                .foregroundColor(Theme.Colors.goldText)
                .themeAppear(appeared, delay: 0.3)
        }

        declarationsList
            .themeAppear(appeared, delay: 0.4)

        if showBridgeCard {
            SpeakLifeBridgeCard(placement: .thirdCapture)
                .themeAppear(appeared, delay: 0.5)
        }
    }

    // MARK: - Actions

    @ViewBuilder
    private var actions: some View {
        if result.won {
            GoldButton(title: String(localized: "Done")) {
                onDone()
            }
            .themeAppear(appeared, delay: 0.5)
        } else {
            VStack(spacing: Theme.Space.s) {
                GoldButton(title: String(localized: "Speak again")) {
                    onSpeakAgain()
                }
                QuietButton(title: String(localized: "Done"), style: .plain) {
                    onDone()
                }
            }
            .themeAppear(appeared, delay: 0.3)
        }
    }

    // MARK: - Schedule

    @MainActor
    private func play() async {
        guard !appeared else { return }
        renderShareImage()
        appeared = true
        UIAccessibility.post(notification: .announcement, argument: headlineAnnouncement)
        guard result.won else { return }
        try? await Task.sleep(nanoseconds: reduceMotion ? 200_000_000 : 650_000_000)
        guard !Task.isCancelled else { return }
        shownScore = result.score
    }

    private var headlineAnnouncement: String {
        result.won ? headline : String(localized: "The storm is still talking. Your words aren't done.")
    }

    @MainActor
    private func renderShareImage() {
        guard result.won, shareImage == nil else { return }
        let card = StormShareCard(stormName: result.script.name, liesSilenced: result.strikes, score: result.score)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let image = renderer.uiImage {
            shareImage = Image(uiImage: image)
        }
    }
}

/// A warm gold light rising from the top of the win screen.
private struct StormSunriseWash: View {
    let visible: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RadialGradient(colors: [Theme.Colors.bubbleGold.opacity(0.42),
                                Theme.Colors.goldDeep.opacity(0.14),
                                Color.clear],
                       center: .top, startRadius: 0, endRadius: 520)
            .ignoresSafeArea()
            .opacity(visible ? 1 : 0)
            .offset(y: visible || reduceMotion ? 0 : -60)
            .animation(.easeOut(duration: reduceMotion ? 0.4 : 1.4), value: visible)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
