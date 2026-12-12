import SwiftUI
import CaptiveCore

/// Speak it: the three parts in order (Name it, Answer it, Beat it), then
/// hold the mic and say both spoken lines out loud, the rebuke first, then
/// the declaration. Handles both
/// `.speakNew(AnswerBox)` and `.speakAgain(UUID)`.
struct SpeakItView: View {

    @EnvironmentObject private var router: AppRouter
    @StateObject private var model: SpeakItViewModel

    @MainActor
    init(mode: SpeakItViewModel.Mode, env: AppEnvironment) {
        _model = StateObject(wrappedValue: SpeakItViewModel(
            mode: mode,
            capture: env.capture,
            storage: env.storage,
            rescheduleReminders: { await env.rescheduleReminders() }
        ))
    }

    @State private var appeared = false

    var body: some View {
        ZStack {
            switch model.state {
            case .loading:
                ProgressView()
                    .tint(Theme.Colors.gold)
                    .accessibilityLabel("Loading")
            case .missing:
                missingState
            case .ready, .saving:
                content
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .premiumBackground(glow: 0.6)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task { await model.load() }
        .onAppear { appeared = true }
        .alert("Not saved", isPresented: errorBinding) {
            Button("OK", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    // MARK: - Content

    private var content: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: Theme.Space.l) {
                    Text("Speak it out loud")
                        .themeText(.title)
                        .foregroundColor(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .themeAppear(appeared)

                    // Name it, Answer it, Beat it, in order. They say the
                    // rebuke, then the declaration; the verse is read.
                    SpokenAnswerParts(rebuke: model.rebuke,
                                      verseText: model.verseText,
                                      reference: model.verseReference,
                                      declaration: model.declaration,
                                      appeared: appeared)
                }
                .padding(.horizontal, Theme.Space.screen)
                .padding(.top, Theme.Space.xl)
                .padding(.bottom, Theme.Space.l)
                .frame(maxWidth: .infinity)
            }

            VStack(spacing: Theme.Space.xs) {
                // Paced for both lines: the rebuke, then the declaration.
                HoldToSpeakMic(declaration: model.spokenLines) { holdMs in
                    speak(holdMs)
                }
                .disabled(model.state == .saving)

                // The typed alternative to holding the mic. While saving, a
                // small spinner stands in its place.
                QuietButton(title: String(localized: "I spoke it"), style: .plain) {
                    speak(0)
                }
                .disabled(model.state == .saving)
                .accessibilityHint("Counts the rebuke and the declaration as spoken without holding the mic.")
                .opacity(model.state == .saving ? 0 : 1)
                .overlay {
                    if model.state == .saving {
                        ProgressView()
                            .tint(Theme.Colors.gold)
                            .accessibilityLabel("Saving")
                    }
                }
                .padding(.horizontal, Theme.Space.screen)
            }
            .padding(.bottom, Theme.Space.screenBottom)
            .themeAppear(appeared, delay: 0.45)
        }
    }

    private var missingState: some View {
        VStack(spacing: Theme.Space.l) {
            Text("This thought isn't here anymore.")
                .themeText(.headline)
                .foregroundColor(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)
            GoldButton(title: String(localized: "Back home")) {
                router.popToRoot()
            }
        }
        .padding(.horizontal, Theme.Space.screen)
    }

    // MARK: - Actions

    private func speak(_ holdMs: Int) {
        Task { @MainActor in
            guard let result = await model.speak(holdDurationMs: holdMs) else { return }
            router.push(.captured(SpokenBox(result: result)))
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }
}
