import SwiftUI
import SpriteKit
import Combine
import CaptiveCore

/// The storm round, full screen. The storm (SpriteKit) fills the back; the
/// lies float in the clouds over the top half; the declaration card, the
/// hold-to-speak storm mic and the "Declare" fallback sit at the bottom.
///
/// The caller presents this in its own full-screen cover and shows
/// `StormEndView` after `onFinish`. It records wins, losses, the sky and the
/// allowance; this view tracks only `.strike(band:)`.
@MainActor
struct StormRoundView: View {

    @StateObject private var model: StormRoundViewModel
    private let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.scenePhase) private var scenePhase

    init(script: StormScript, cards: [StormCard], isComeback: Bool, env: AppEnvironment,
         onFinish: @escaping (StormRoundResult) -> Void, onClose: @escaping () -> Void) {
        let analytics = env.analytics
        _model = StateObject(wrappedValue: StormRoundViewModel(script: script, cards: cards,
                                                               isComeback: isComeback,
                                                               analytics: analytics,
                                                               onFinish: onFinish))
        self.onClose = onClose
    }

    var body: some View {
        ZStack {
            SpriteView(scene: model.scene, options: [.shouldCullNonVisibleNodes])
                .ignoresSafeArea()
                .accessibilityHidden(true)

            bottomScrim

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, Theme.Space.screen)
                    .padding(.top, Theme.Space.xs)

                ZStack {
                    StormLieField(cards: model.cards,
                                  currentIndex: model.currentIndex,
                                  struck: model.struckIndices,
                                  revealed: model.liesRevealed,
                                  reduceMotion: reduceMotion) { index, frame in
                        model.setLieFrame(index, frame)
                    }
                    .padding(.horizontal, Theme.Space.screen)
                    .padding(.top, Theme.Space.m)
                    .frame(maxHeight: .infinity, alignment: .top)

                    countIn
                    outcomeLine
                }
                .frame(maxHeight: .infinity)

                bottomPanel
                    .padding(.horizontal, Theme.Space.screen)
                    .padding(.bottom, Theme.Space.s)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .statusBarHidden(true)
        .task {
            model.setReduceMotion(reduceMotion)
            await model.start()
        }
        .onChange(of: reduceMotion) { _, value in
            model.setReduceMotion(value)
        }
        .onChange(of: scenePhase) { _, phase in
            model.scenePhaseChanged(isActive: phase == .active)
        }
        .onReceive(NotificationCenter.default
            .publisher(for: ProcessInfo.thermalStateDidChangeNotification)
            .receive(on: RunLoop.main)) { _ in
                model.thermalStateChanged()
        }
        .onDisappear {
            model.tearDown()
        }
    }

    // MARK: - Top

    private var topBar: some View {
        ZStack {
            HStack {
                Button {
                    model.close()
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(Theme.Fonts.ui(16, weight: .semibold))
                        .foregroundColor(Theme.Colors.textPrimary)
                        .frame(width: Theme.Space.tapTarget, height: Theme.Space.tapTarget)
                        .premiumGlass(in: Circle())
                }
                .buttonStyle(GoldPressStyle(scale: 0.94, haptic: .selection))
                .accessibilityLabel(Text("Close"))
                .accessibilityHint(Text("Leaves the storm."))

                Spacer()

                scoreView
            }

            StormTimerView(startDate: model.startDate, endDate: model.endDate, length: model.round.length)
        }
    }

    private var scoreView: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text("Score")
                .themeText(.eyebrow)
                .foregroundColor(Theme.Colors.goldText)
            Text(model.round.score.formatted())
                .font(ThemeTextStyle.headline.font.monospacedDigit())
                .foregroundStyle(Theme.Gradients.goldText)
                .contentTransition(.numericText(value: Double(model.round.score)))
                .animation(.easeOut(duration: 0.3), value: model.round.score)
        }
        .overlay(alignment: .bottomTrailing) {
            if let pop = model.pop {
                StormPointsPop(pop: pop)
                    .id(pop.id)
                    .offset(y: 30)
                    .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                            removal: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.3), value: model.pop)
        .frame(minWidth: Theme.Space.tapTarget, alignment: .trailing)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Score"))
        .accessibilityValue(Text(model.round.score.formatted()))
    }

    // MARK: - Middle

    private var countIn: some View {
        Text("The storm rolls in")
            .themeText(.title)
            .foregroundColor(Theme.Colors.textPrimary)
            .multilineTextAlignment(.center)
            .shadow(color: Color.black.opacity(0.6), radius: 12)
            .padding(.horizontal, Theme.Space.screen)
            .opacity(model.phase == .countIn ? 1 : 0)
            .scaleEffect(model.phase == .countIn || reduceMotion ? 1 : 1.06)
            .animation(.easeInOut(duration: 0.6), value: model.phase)
            .allowsHitTesting(false)
            .accessibilityHidden(model.phase != .countIn)
    }

    @ViewBuilder
    private var outcomeLine: some View {
        let text: String? = {
            switch model.phase {
            case .won: return String(localized: "The storm is breaking.")
            case .lost: return String(localized: "The storm is still talking.")
            default: return nil
            }
        }()
        Text(text ?? "")
            .themeText(.title)
            .foregroundStyle(model.phase == .won
                             ? AnyShapeStyle(Theme.Gradients.goldText)
                             : AnyShapeStyle(Theme.Colors.textPrimary))
            .multilineTextAlignment(.center)
            .shadow(color: Color.black.opacity(0.55), radius: 14)
            .padding(.horizontal, Theme.Space.screen)
            .opacity(text == nil ? 0 : 1)
            .animation(.easeInOut(duration: 0.8).delay(0.4), value: model.phase)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: - Bottom

    /// Keeps the card and the mic readable over a bright strike.
    private var bottomScrim: some View {
        VStack {
            Spacer()
            LinearGradient(colors: [Theme.Colors.nightDeep.opacity(0),
                                    Theme.Colors.nightDeep.opacity(reduceTransparency ? 0.95 : 0.7)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 420)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var isPlayingOrCounting: Bool {
        model.phase == .playing || model.phase == .countIn
    }

    private var bottomPanel: some View {
        VStack(spacing: Theme.Space.s) {
            statusLine

            if let card = model.currentCard, model.phase == .playing {
                StormDeclarationCard(card: card)
                    .id(card.id)
                    .transition(reduceMotion
                                ? AnyTransition.opacity
                                : AnyTransition.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                                           removal: .opacity))
            }

            if isPlayingOrCounting {
                StormMicButton(listener: model.listener,
                               isHolding: model.isHolding,
                               isEnabled: model.canSpeak,
                               onPress: { model.pressBegan() },
                               onRelease: { model.pressEnded() },
                               onDeclare: { model.declareTapped() })

                GlassButton(title: String(localized: "Declare"), systemImage: "bolt.fill") {
                    model.declareTapped()
                }
                .frame(maxWidth: 240)
                .disabled(!model.canDeclare)
                .accessibilityHint(Text("Strikes the lie without speaking."))
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.3) : Theme.Motion.appear, value: model.currentIndex)
        .animation(.easeOut(duration: 0.4), value: model.phase)
    }

    /// The live transcript while holding, a hint after a miss, or the mic
    /// notice. Fixed height so the layout never jumps.
    private var statusLine: some View {
        StormStatusLine(listener: model.listener,
                        isHolding: model.isHolding,
                        isResolving: model.isResolving,
                        hint: model.hint,
                        notice: model.micNotice,
                        isPlaying: model.phase == .playing)
    }
}

// MARK: - Status line

/// Observes the listener for the partial transcript, so the rest of the
/// round does not redraw on every word.
private struct StormStatusLine: View {
    @ObservedObject var listener: StormListener
    let isHolding: Bool
    let isResolving: Bool
    let hint: String?
    let notice: String?
    let isPlaying: Bool

    var body: some View {
        Group {
            if isHolding {
                Text(listener.partial.isEmpty ? String(localized: "Speak it out loud\u{2026}") : listener.partial)
                    .foregroundColor(Theme.Colors.textSecondary.opacity(0.75))
                    .italic(!listener.partial.isEmpty)
            } else if isResolving {
                Text(listener.partial.isEmpty ? String(localized: "Listening\u{2026}") : listener.partial)
                    .foregroundColor(Theme.Colors.textSecondary.opacity(0.75))
            } else if let hint {
                Text(hint)
                    .foregroundColor(Theme.Colors.goldText)
            } else if let notice {
                Text(notice)
                    .foregroundColor(Theme.Colors.textSecondary)
            } else if isPlaying {
                Text("Hold the mic and speak it out loud")
                    .foregroundColor(Theme.Colors.textSecondary)
            } else {
                Text(verbatim: " ")
            }
        }
        .themeText(.callout)
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, minHeight: 40)
        .animation(.easeInOut(duration: 0.2), value: hint)
        .accessibilityHidden(isHolding)
    }
}

// MARK: - Points pop

private struct StormPointsPop: View {
    let pop: StormRoundViewModel.PointsPop

    var body: some View {
        HStack(spacing: Theme.Space.xxs) {
            Text(verbatim: "+\(pop.points)")
                .font(Theme.Fonts.ui(15, weight: .semibold).monospacedDigit())
            if let label = bandLabel {
                Text(label)
                    .themeText(.caption)
            }
        }
        .foregroundColor(Theme.Colors.goldText)
        .fixedSize()
        .accessibilityHidden(true)
    }

    private var bandLabel: String? {
        switch pop.band {
        case .tap, .steady: return nil
        case .strong: return String(localized: "Strong")
        case .full: return String(localized: "Full voice")
        }
    }
}
