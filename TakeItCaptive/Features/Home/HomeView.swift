import SwiftUI
import CaptiveCore

/// Home: calm and mostly empty. The gold counter at the top (or, before the
/// first capture, one line inviting it), History and Settings behind small
/// glass icons, one editorial prompt, one glass field, one mic, "Answer it".
struct HomeView: View {

    @EnvironmentObject private var router: AppRouter
    @StateObject private var model: HomeViewModel
    @FocusState private var fieldFocused: Bool
    @State private var appeared = false

    @MainActor
    init(env: AppEnvironment) {
        _model = StateObject(wrappedValue: HomeViewModel(
            capture: env.capture,
            storage: env.storage,
            speech: env.speech
        ))
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
                .padding(.horizontal, Theme.Space.screen)
                .padding(.top, Theme.Space.xs)

            ScrollView {
                VStack(spacing: 0) {
                    counterHero
                        .padding(.top, Theme.Space.xs)
                        .themeAppear(appeared && model.hasLoadedCounter)

                    VStack(alignment: .leading, spacing: Theme.Space.l) {
                        Text("What thought is trying to take ground?")
                            .themeText(.title)
                            .foregroundColor(Theme.Colors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityAddTraits(.isHeader)
                            .themeAppear(appeared, delay: 0.15)

                        VStack(alignment: .leading, spacing: Theme.Space.s) {
                            inputRow

                            if let notice = model.notice {
                                Text(notice)
                                    .themeText(.caption)
                                    .foregroundColor(Theme.Colors.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.horizontal, Theme.Space.xxs)
                                    .transition(.opacity)
                            }
                        }
                        .themeAppear(appeared, delay: 0.3)
                    }
                    .padding(.top, Theme.Space.xxl)
                }
                .padding(.horizontal, Theme.Space.screen)
                .padding(.bottom, Theme.Space.l)
                .animation(.easeOut(duration: 0.25), value: model.notice)
            }
            .scrollDismissesKeyboard(.interactively)

            GoldButton(title: "Answer it", isLoading: model.isSubmitting) {
                submit()
            }
            .disabled(!model.canSubmit && !model.isSubmitting)
            .accessibilityHint("Finds a verse and a declaration that answer your thought.")
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.s)
            .padding(.bottom, Theme.Space.screenBottom)
        }
        .premiumBackground(glow: 0.4)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            appeared = true
            Task { @MainActor in await model.refreshCounter() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            Task { @MainActor in await model.refreshCounter() }
        }
        .onDisappear { model.stopDictation() }
    }

    // MARK: - Top

    private var topBar: some View {
        HStack {
            HomeGlassIconButton(systemName: "clock.arrow.circlepath", label: "History") {
                router.push(.history)
            }
            Spacer()
            HomeGlassIconButton(systemName: "gearshape", label: "Settings") {
                router.push(.settings)
            }
        }
    }

    /// The gold hero number, or before the first capture a short line that
    /// invites one instead of a lonely 0.
    @ViewBuilder
    private var counterHero: some View {
        if model.totalSpoken > 0 {
            VStack(spacing: Theme.Space.xxs) {
                RollingCounter(value: model.totalSpoken, font: ThemeTextStyle.counter.font)
                    .foregroundStyle(Theme.Gradients.goldText)
                    .shadow(color: Theme.Colors.gold.opacity(0.35), radius: 18)
                Text(model.totalSpoken == 1 ? "declaration spoken" : "declarations spoken")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(model.totalSpoken == 1
                                ? "1 declaration spoken"
                                : "\(model.totalSpoken) declarations spoken")
        } else {
            VStack(spacing: Theme.Space.s) {
                CaptiveMark(revealed: true, glow: true, haptic: false)
                    .frame(width: 64, height: 64)
                    .accessibilityHidden(true)
                Text("Your first thought is waiting.\nName it below, then speak the answer.")
                    .themeText(.callout)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Input

    private var inputRow: some View {
        ThemeGlassGroup(spacing: Theme.Space.s) {
            HStack(alignment: .bottom, spacing: Theme.Space.s) {
                TextField(
                    "",
                    text: $model.text,
                    prompt: Text("Type it as it sounds in your head")
                        .foregroundColor(Theme.Colors.muted),
                    axis: .vertical
                )
                .lineLimit(3...8)
                .focused($fieldFocused)
                .glassField(isFocused: fieldFocused || model.isListening)
                .accessibilityLabel("Your thought")
                .accessibilityHint("Type the thought, or use the microphone button to dictate it.")

                micButton
            }
        }
    }

    private var micButton: some View {
        let listening = model.isListening
        return Button {
            Task { @MainActor in await model.toggleDictation() }
        } label: {
            Image(systemName: listening ? "stop.fill" : "mic.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(listening ? Theme.Colors.ink : Theme.Colors.goldText)
                .frame(width: Theme.Space.control, height: Theme.Space.control)
                .background {
                    if listening {
                        Circle().fill(Theme.Gradients.goldFill)
                    }
                }
                .contentShape(Circle())
                .premiumGlass(in: Circle(),
                              tint: listening ? Theme.Colors.gold.opacity(0.3) : nil,
                              interactive: true)
                .background {
                    GoldHalo(shape: Circle(), strength: listening ? 0.6 : 0)
                }
                .animation(Theme.Motion.select, value: listening)
        }
        // The light selection tick on every toggle, on touch-down.
        .buttonStyle(GoldPressStyle(scale: 0.92, haptic: .selection))
        .disabled(model.isSubmitting)
        .accessibilityLabel(listening ? "Stop dictation" : "Dictate your thought")
        .accessibilityHint(listening
            ? "Stops listening and keeps what you said."
            : "Speak your thought and it is typed into the field. Nothing is recorded.")
    }

    // MARK: - Actions

    private func submit() {
        fieldFocused = false
        Task { @MainActor in
            guard let outcome = await model.submit() else { return }
            switch outcome {
            case .crisis:
                router.showCrisis()
            case .needsPaywall:
                router.showPaywall(.allowance)
            case .answered(let answer):
                router.push(.answer(AnswerBox(answer: answer)))
            }
        }
    }
}

/// A small round glass button holding one SF Symbol (History, Settings).
private struct HomeGlassIconButton: View {
    let systemName: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(Theme.Colors.textSecondary)
                .frame(width: Theme.Space.tapTarget, height: Theme.Space.tapTarget)
                .contentShape(Circle())
                .premiumGlass(in: Circle(), interactive: true)
        }
        .buttonStyle(GoldPressStyle(scale: 0.92, haptic: .selection))
        .accessibilityLabel(label)
    }
}
