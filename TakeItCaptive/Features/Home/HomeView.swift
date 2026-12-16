import SwiftUI
import StoreKit
import CaptiveCore

/// Home: calm and mostly empty. The gold counter at the top (or, before the
/// first capture, one line inviting it), History and Settings behind small
/// glass icons, one editorial prompt, one glass field, one mic, "Answer it".
/// Behind the counter, Storm mode's sky shows the current storm stage; the
/// sky capsule under the counter (or a tap on the open sky) starts a round.
struct HomeView: View {

    @EnvironmentObject private var router: AppRouter
    @StateObject private var model: HomeViewModel
    /// The morning or evening check-in, asked right here on Home.
    @StateObject private var gate: GateCheckInModel
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var fieldFocused: Bool
    @State private var appeared = false
    /// True between onAppear and onDisappear: the sky's video plays and its
    /// minute timer runs only while Home is on screen.
    @State private var isOnScreen = false

    private let analytics: AnalyticsTracking

    @MainActor
    init(env: AppEnvironment) {
        _model = StateObject(wrappedValue: HomeViewModel(
            capture: env.capture,
            safety: env.safety,
            storage: env.storage,
            speech: env.speech
        ))
        _gate = StateObject(wrappedValue: GateCheckInModel(
            capture: env.capture, storage: env.storage, quickCatch: env.quickCatch,
            progress: env.checkInProgress, safety: env.safety, analytics: env.analytics))
        analytics = env.analytics
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
                .padding(.horizontal, Theme.Space.screen)
                .padding(.top, Theme.Space.xs)

            CuedScroll(alignment: .center, spacing: 0, top: 0) {
                VStack(spacing: 0) {
                    skyArea

                    if gate.isOpen {
                        GateCheckInCard(model: gate) { model.refreshInbox() }
                            .padding(.top, Theme.Space.l)
                            .transition(.opacity)
                    } else if let slot = model.suggestedCheckIn {
                        checkInBanner(slot)
                            .padding(.top, Theme.Space.l)
                            .transition(.opacity)
                    }

                    if model.caughtCount > 0 {
                        inboxBanner
                            .padding(.top, Theme.Space.l)
                            .transition(.opacity)
                    }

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

                            privacyLine

                            if let message = model.declinedMessage {
                                declinedCard(message)
                                    .transition(.opacity)
                            }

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
                    .padding(.top, Theme.Space.xl)
                }
                .animation(.easeOut(duration: 0.25), value: model.notice)
                .animation(.easeOut(duration: 0.25), value: gate.isOpen)
                .animation(.easeOut(duration: 0.25), value: model.declinedMessage)
            }
            .scrollDismissesKeyboard(.interactively)
            .pinnedActions {
                GoldButton(title: String(localized: "Answer it"), isLoading: model.isSubmitting) {
                    submit()
                }
                .disabled(!model.canSubmit && !model.isSubmitting)
                .accessibilityHint(Text("Writes a rebuke, a verse and a declaration that answer your thought."))
            }
        }
        .background {
            HomeSkyLayer(stage: model.sky.stage, isPlaying: skyIsPlaying) {
                openSky()
            }
            .opacity(appeared ? 1 : 0)
            .animation(.easeOut(duration: 0.8), value: appeared)
        }
        .premiumBackground(glow: 0.4)
        .toolbar(.hidden, for: .navigationBar)
        // A rating request Captured earned is made here, once Home is back
        // on screen, never over the "Taken captive" moment.
        .task(id: router.pendingReview) { await requestPendingReview() }
        // A tapped check-in notification opens its questions here.
        .task(id: router.requestedCheckIn) { await openRequestedCheckIn() }
        .onAppear {
            appeared = true
            isOnScreen = true
            model.refreshSky()
            model.refreshInbox()
            Task { @MainActor in await model.refreshCounter() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .quickCatchDidChange)) { _ in
            model.refreshInbox()
            gate.refreshFromInbox()
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            Task { @MainActor in await model.refreshCounter() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .stormProgressDidChange)) { _ in
            Task { @MainActor in
                model.refreshSky()
                await model.refreshCounter()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.refreshSky()
                model.refreshInbox()
            }
        }
        // "Clear for 14 hours" counts down, and the sky darkens on schedule,
        // while Home stays open.
        .task(id: isOnScreen) {
            guard isOnScreen else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                guard !Task.isCancelled else { break }
                model.refreshSky()
            }
        }
        .onDisappear {
            isOnScreen = false
            model.stopDictation()
        }
        .onChange(of: model.text) { _, _ in model.textDidChange() }
    }

    // MARK: - Rating prompt

    /// Asks for the rating Captured earned, a beat after Done brings Home
    /// back (the pop has finished by then). Taken once: if anything else is
    /// on screen by then, it is skipped rather than shown over it.
    @MainActor
    private func requestPendingReview() async {
        guard let pending = router.pendingReview else { return }
        try? await Task.sleep(nanoseconds: 600_000_000)
        guard !Task.isCancelled, router.pendingReview == pending else { return }
        router.pendingReview = nil
        guard router.path.isEmpty, router.cover == nil else { return }
        requestReview()
        analytics.track(.reviewPromptRequested(placement: pending.placement))
    }

    // MARK: - Top

    private var topBar: some View {
        HStack {
            HomeGlassIconButton(systemName: "clock.arrow.circlepath", label: String(localized: "History")) {
                router.push(.history)
            }
            Spacer()
            HomeGlassIconButton(systemName: "gearshape", label: String(localized: "Settings")) {
                router.push(.settings)
            }
        }
    }

    // MARK: - Sky

    /// The counter and the sky capsule, over the open sky. A tap anywhere in
    /// this area (outside the capsule) starts a round too.
    private var skyArea: some View {
        VStack(spacing: Theme.Space.s) {
            counterHero
                .themeAppear(appeared && model.hasLoadedCounter)

            StormSkyCapsule(state: model.sky, clearHoursLeft: model.clearHoursLeft) {
                startStorm()
            }
            .themeAppear(appeared, delay: 0.1)
        }
        .padding(.top, Theme.Space.xs)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { openSky() }
    }

    /// The sky's video runs only while Home is what the player sees.
    private var skyIsPlaying: Bool {
        scenePhase == .active && isOnScreen && router.cover == nil && router.path.isEmpty
    }

    /// A tap on the open sky. While the keyboard or dictation is up, the
    /// first tap only puts the keyboard away, so dismissing it never starts
    /// a round by surprise.
    private func openSky() {
        guard !fieldFocused, !model.isListening else {
            fieldFocused = false
            return
        }
        guard !model.isSubmitting else { return }
        Haptics.selection()
        startStorm()
    }

    /// Opens a round on the player's last storm (a library storm when there
    /// is none yet).
    private func startStorm() {
        guard !model.isSubmitting else { return }
        fieldFocused = false
        model.stopDictation()
        router.startStorm(StormLaunch(kind: .lastStorm, entry: .home))
    }

    // MARK: - Quick Catch

    /// "Guard the gate" in the morning, "Review the gate" in the evening.
    /// A tap opens its questions right here, in place of the card.
    private func checkInBanner(_ slot: CheckInSlot) -> some View {
        Button {
            fieldFocused = false
            Task { @MainActor in await gate.open(slot) }
        } label: {
            HStack(spacing: Theme.Space.s) {
                Image(systemName: slot == .morning ? "sunrise.fill" : "moon.stars.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.Colors.goldText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(slot == .morning ? String(localized: "Guard the gate") : String(localized: "Review the gate"))
                        .themeText(.bodyEmphasis)
                        .foregroundColor(Theme.Colors.textPrimary)
                    Text(slot == .morning ? String(localized: "Morning check-in, 5 quick questions")
                                          : String(localized: "Evening check-in, under a minute"))
                        .themeText(.caption)
                        .foregroundColor(Theme.Colors.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.Colors.muted)
                    .accessibilityHidden(true)
            }
            .padding(Theme.Space.m)
            .premiumGlass(cornerRadius: Theme.Radius.medium, interactive: true)
        }
        .buttonStyle(GoldPressStyle(scale: 0.98, haptic: .selection))
    }

    /// "3 caught, waiting": opens the Inbox.
    private var inboxBanner: some View {
        Button {
            router.push(.inbox)
        } label: {
            HStack(spacing: Theme.Space.s) {
                Image(systemName: "tray.full.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.Colors.goldText)
                    .accessibilityHidden(true)
                Text("\(model.caughtCount) caught, waiting to be answered")
                    .themeText(.bodyEmphasis)
                    .foregroundColor(Theme.Colors.textPrimary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.Colors.muted)
                    .accessibilityHidden(true)
            }
            .padding(Theme.Space.m)
            .premiumGlass(cornerRadius: Theme.Radius.medium, interactive: true)
        }
        .buttonStyle(GoldPressStyle(scale: 0.98, haptic: .selection))
    }

    private func openRequestedCheckIn() async {
        guard let slot = router.requestedCheckIn else { return }
        router.requestedCheckIn = nil
        fieldFocused = false
        await gate.open(slot)
    }

    // MARK: - Counter

    /// The gold hero number, or before the first capture a short line that
    /// invites one instead of a lonely 0.
    @ViewBuilder
    private var counterHero: some View {
        if model.totalSpoken > 0 {
            VStack(spacing: Theme.Space.xxs) {
                RollingCounter(value: model.totalSpoken, font: ThemeTextStyle.counter.font)
                    .foregroundStyle(Theme.Gradients.goldText)
                    .shadow(color: Theme.Colors.gold.opacity(0.35), radius: 18)
                CounterCaption(count: model.totalSpoken)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(model.totalSpoken) declarations spoken"))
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

    /// The honesty line (spec, "Privacy"): the thought leaves the phone for
    /// this one answer and is not kept on the server.
    private var privacyLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.xs) {
            Image(systemName: "lock.fill")
                .font(Theme.Fonts.ui(11, weight: .semibold))
                .foregroundColor(Theme.Colors.muted)
                .accessibilityHidden(true)
            Text("Your thought is sent to write your answer, then forgotten. It's never stored on our server.")
                .themeText(.caption)
                .foregroundColor(Theme.Colors.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Theme.Space.xxs)
        .accessibilityElement(children: .combine)
    }

    /// Claude would not write for this thought. A calm word instead of an
    /// answer; their words stay in the field so they can say it another way.
    private func declinedCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.s) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 16, weight: .regular))
                .foregroundColor(Theme.Colors.cloudLight)
                .accessibilityHidden(true)
            Text(message)
                .themeText(.body)
                .foregroundColor(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themeCard()
        .accessibilityElement(children: .combine)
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
        .accessibilityLabel(listening ? String(localized: "Stop dictation") : String(localized: "Dictate your thought"))
        .accessibilityHint(listening
            ? String(localized: "Stops listening and keeps what you said.")
            : String(localized: "Speak your thought and it is typed into the field. Nothing is recorded."))
    }

    // MARK: - Actions

    private func submit() {
        fieldFocused = false
        Task { @MainActor in
            guard let step = await model.submitForSort() else { return }
            let outcome: CaptureOutcome
            switch step {
            case .sort(let thought, let method):
                router.push(.sort(SortBox(thought: thought, inputMethod: method)))
                return
            case .outcome(let result):
                outcome = result
            }
            switch outcome {
            case .crisis:
                router.showCrisis()
            case .needsPaywall:
                router.showPaywall(.allowance)
            case .answered(let answer):
                router.push(.answer(AnswerBox(answer: answer)))
            case .declined:
                // The view model shows the calm message under the field. No
                // answer, nothing stored, nothing counted.
                Haptics.soft()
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
