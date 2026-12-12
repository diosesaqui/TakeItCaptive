import SwiftUI
import CaptiveCore

/// Speak it: hold the mic and say the declaration out loud. Handles both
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
                VStack(spacing: Theme.Space.m) {
                    ThemeEyebrow("Speak it out loud")
                        .accessibilityAddTraits(.isHeader)
                        .themeAppear(appeared)

                    Text(model.declaration)
                        .themeText(.declaration)
                        .foregroundStyle(Theme.Gradients.goldText)
                        .shadow(color: Theme.Colors.gold.opacity(0.22), radius: 14)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .themeAppear(appeared, delay: 0.15)

                    if !model.verseReference.isEmpty {
                        Text(model.verseReference)
                            .themeText(.eyebrow)
                            .foregroundColor(Theme.Colors.muted)
                            .padding(.top, Theme.Space.xs)
                            .themeAppear(appeared, delay: 0.3)
                    }
                }
                .padding(.horizontal, Theme.Space.screen)
                .padding(.top, Theme.Space.xl)
                .padding(.bottom, Theme.Space.l)
                .frame(maxWidth: .infinity)
            }

            VStack(spacing: Theme.Space.xs) {
                HoldToSpeakMic(declaration: model.declaration) { holdMs in
                    speak(holdMs)
                }
                .disabled(model.state == .saving)

                // The typed alternative to holding the mic. While saving, a
                // small spinner stands in its place.
                QuietButton(title: "I spoke it", style: .plain) {
                    speak(0)
                }
                .disabled(model.state == .saving)
                .accessibilityHint("Counts the declaration as spoken without holding the mic.")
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
            GoldButton(title: "Back home") {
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
