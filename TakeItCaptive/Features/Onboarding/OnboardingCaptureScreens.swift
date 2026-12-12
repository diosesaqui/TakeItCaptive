//
//  OnboardingCaptureScreens.swift
//  TakeItCaptive
//
//  Acts 4 and 5: the first real capture and the reminder screen.
//
//    Name it and answer it: the Home prompt with their topic's example
//    thought pre-filled. It goes through the real capture service, so safety
//    runs first; a crisis entry shows the crisis screen and stops here, and a
//    decline from Claude shows its calm message with no answer. The answer
//    shows its three parts in order: Name it (the rebuke), Answer it (the
//    verse from the bundled Bible), Beat it (the declaration, in gold).
//    Beat it: they say the rebuke, then the declaration, out loud on the
//    shared mic (HoldToSpeakMic). The mark's gold bubble rises, the counter
//    lands on 1, and 1.5 seconds later the App Store rating prompt is
//    requested.
//    Reminder: 5 times a day weighted to their hardest time, then the iOS
//    permission prompt.
//

import SwiftUI
import StoreKit
import CaptiveCore

// MARK: - Name it and answer it

struct OnboardingNameItScreen: View {
    @ObservedObject var model: OnboardingViewModel

    @FocusState private var focused: Bool
    @State private var visible = false

    init(model: OnboardingViewModel) { self.model = model }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: OnboardingMetrics.section) {
                    ThemeEyebrow(model.answer == nil
                                 ? String(localized: "Name it")
                                 : String(localized: "It is written"))
                        .themeAppear(visible)
                    if let answer = model.answer {
                        answerCard(answer)
                    } else {
                        prompt
                        if let declined = model.declinedMessage {
                            declinedCard(declined)
                                .transition(.opacity)
                        }
                    }
                    if let message = model.errorMessage {
                        Text(message)
                            .themeText(.callout)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.Space.screen)
                .padding(.top, OnboardingMetrics.top)
                .padding(.bottom, Theme.Space.l)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)

            VStack(spacing: Theme.Space.xs) {
                if model.answer == nil {
                    GoldButton(title: String(localized: "Answer it"), isLoading: model.isAnswering) {
                        focused = false
                        Task { await model.submitThought() }
                    }
                    .disabled(model.thoughtText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } else {
                    GoldButton(title: String(localized: "Now beat it")) {
                        model.advance(from: .nameIt)
                    }
                    QuietButton(title: String(localized: "Change the thought")) {
                        model.editThoughtAgain()
                    }
                }
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.bottom, Theme.Space.screenBottom)
        }
        .animation(.easeInOut(duration: 0.35), value: model.answer)
        .animation(.easeOut(duration: 0.25), value: model.declinedMessage)
        .onChange(of: model.thoughtText) { _, _ in model.thoughtTextDidChange() }
        .onAppear {
            model.prepareThought()
            visible = true
        }
    }

    /// Claude would not write for this thought: a calm word, no answer.
    private func declinedCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.s) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(Theme.Colors.cloudLight)
                .accessibilityHidden(true)
            Text(message)
                .themeText(.body)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .premiumGlass(cornerRadius: Theme.Radius.large)
        .accessibilityElement(children: .combine)
    }

    /// The Home prompt, pre-filled with the example thought for their first topic.
    private var prompt: some View {
        VStack(alignment: .leading, spacing: OnboardingMetrics.section) {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                OnboardingTitle("What thought is trying to take ground?")
                    .themeAppear(visible, delay: 0.2)
                Text("Here's one people often name. Make it yours, or keep it.")
                    .themeText(.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .themeAppear(visible, delay: 0.5)
            }
            TextField("", text: $model.thoughtText,
                      prompt: Text("Type the thought").foregroundColor(Theme.Colors.muted),
                      axis: .vertical)
                .lineLimit(2...6)
                .focused($focused)
                .submitLabel(.done)
                .glassField(isFocused: focused, cornerRadius: Theme.Radius.large)
                .accessibilityLabel("The thought")
                .accessibilityHint("Edit it to say it your way, then tap Answer it.")
                .themeAppear(visible, delay: 0.8)
            // The same honesty line as Home: it is sent for this one answer.
            Text("Your thought is sent to write your answer, then forgotten. It's never stored on our server.")
                .themeText(.caption)
                .foregroundStyle(Theme.Colors.muted)
                .fixedSize(horizontal: false, vertical: true)
                .themeAppear(visible, delay: 1.0)
        }
    }

    /// The real answer, labeled "It is written": the thought, then its three
    /// parts in order (Name it, Answer it, Beat it).
    private func answerCard(_ answer: Answer) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            Text("\u{201C}\(answer.thought)\u{201D}")
                .themeText(.callout)
                .foregroundStyle(Theme.Colors.muted)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Your thought: \(answer.thought)")
            Rectangle()
                .fill(Theme.Colors.hairline)
                .frame(height: 1)
                .accessibilityHidden(true)
            AnswerParts(answer: answer, size: .compact)
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .premiumGlass(cornerRadius: Theme.Radius.large)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }
}

// MARK: - Beat it

struct OnboardingBeatItScreen: View {
    @ObservedObject var model: OnboardingViewModel

    @Environment(\.requestReview) private var requestReview
    @State private var visible = false
    @State private var counter = 0
    @State private var landed = false
    @State private var reviewRequested = false
    /// The mark's gold bubble, risen in front of the cloud once it is spoken.
    @State private var markRevealed: Bool
    /// They used "I said it out loud" rather than the mic.
    @State private var spokeByTap = false

    init(model: OnboardingViewModel) {
        self.model = model
        _markRevealed = State(initialValue: model.spoken != nil)
    }

    private var isSpoken: Bool { model.spoken != nil }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: OnboardingMetrics.section) {
                    // The signature capture: the thought cloud waits while they
                    // speak; once it is spoken the gold bubble rises in front of
                    // it. Exactly one capture haptic: HoldToSpeakMic fires it on
                    // a counted release; for the tap path this screen fires it
                    // when the save lands. The mark itself stays silent.
                    CaptiveMark(revealed: markRevealed, glow: true, haptic: false)
                        .frame(width: 120, height: 120)
                        .themeAppear(visible)
                    VStack(spacing: Theme.Space.s) {
                        Text(isSpoken ? String(localized: "Taken captive.") : String(localized: "Speak it out loud."))
                            .themeText(.title)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .contentTransition(.opacity)
                            .animation(.easeInOut(duration: 0.35), value: isSpoken)
                            .themeAppear(visible, delay: 0.2)
                    }
                    if let answer = model.answer {
                        // Name it, Answer it, Beat it. They say the rebuke,
                        // then the declaration.
                        SpokenAnswerParts(answer: answer, appeared: visible)
                    }
                    if isSpoken {
                        spokenMoment
                    }
                    if let message = model.errorMessage {
                        Text(message)
                            .themeText(.callout)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Theme.Space.screen)
                .padding(.top, Theme.Space.xxxl)
                .padding(.bottom, Theme.Space.l)
            }
            .scrollBounceBehavior(.basedOnSize)

            bottom
                .padding(.horizontal, Theme.Space.screen)
                .padding(.bottom, Theme.Space.screenBottom)
        }
        .onAppear { visible = true }
        .onChange(of: model.spoken) { _, spoken in
            guard let spoken else { return }
            // The bubble rises; the tap path gets its capture haptic here
            // (the mic already fired its own on release).
            markRevealed = true
            if spokeByTap { Haptics.capture() }
            // Let the screen change land, then roll the counter up.
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 350_000_000)
                counter = spoken.totalSpoken
            }
        }
    }

    @ViewBuilder
    private var bottom: some View {
        if isSpoken || model.errorMessage != nil {
            GoldButton(title: String(localized: "Continue")) {
                model.advance(from: .beatIt)
            }
            .opacity(landed || model.errorMessage != nil ? 1 : 0)
            .disabled(!(landed || model.errorMessage != nil))
            .animation(.easeOut(duration: 0.4), value: landed)
        } else if let answer = model.answer {
            VStack(spacing: Theme.Space.xs) {
                // Paced for both spoken lines: the rebuke, then the declaration.
                HoldToSpeakMic(declaration: SpokenAnswerParts.spokenLines(rebuke: answer.rebuke,
                                                                           declaration: answer.declaration)) { holdDurationMs in
                    spokeByTap = false
                    Task { await model.completeSpoken(holdDurationMs: holdDurationMs) }
                }
                .disabled(model.isSavingSpoken)
                // The tap alternative for anyone who can't hold the mic. The
                // speaking is still out loud; nothing is recorded either way.
                QuietButton(title: String(localized: "I said it out loud")) {
                    spokeByTap = true
                    Task { await model.completeSpoken(holdDurationMs: 0) }
                }
                .disabled(model.isSavingSpoken)
            }
        } else {
            // No answer to speak (should not happen): don't strand them.
            GoldButton(title: String(localized: "Continue")) {
                model.advance(from: .beatIt)
            }
        }
    }

    private var spokenMoment: some View {
        VStack(spacing: Theme.Space.s) {
            RollingCounter(value: counter, font: ThemeTextStyle.counter.font,
                           accessibilityText: String(localized: "\(counter) thoughts taken captive")) {
                withAnimation(Theme.Motion.land) { landed = true }
                requestReviewSoon()
            }
            .tracking(ThemeTextStyle.counter.tracking)
            .foregroundStyle(Theme.Gradients.goldText)
            .shadow(color: Theme.Colors.gold.opacity(landed ? 0.5 : 0.15), radius: landed ? 20 : 8)
            .scaleEffect(landed ? 1.06 : 1)
            Text("That's how Jesus did it.")
                .themeText(.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)
                .opacity(landed ? 1 : 0)
                .animation(.easeOut(duration: 0.5), value: landed)
        }
        .padding(.vertical, Theme.Space.l)
        .padding(.horizontal, Theme.Space.xl)
        .premiumGlass(cornerRadius: Theme.Radius.xLarge)
        .transition(.opacity)
    }

    /// The emotional high point of onboarding: ask once the counter lands.
    /// Apple decides whether to show it; the code requests and moves on.
    @MainActor
    private func requestReviewSoon() {
        guard !reviewRequested else { return }
        reviewRequested = true
        // CaptureService applies the session rules (never after a crisis entry).
        guard model.spoken?.requestReview != nil else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            requestReview()
            model.trackReviewRequested()
        }
    }
}

// MARK: - Reminder

struct OnboardingReminderScreen: View {
    @ObservedObject var model: OnboardingViewModel
    @State private var visible = false

    init(model: OnboardingViewModel) { self.model = model }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: OnboardingMetrics.section) {
                    ThemeEyebrow(String(localized: "Speak it again"))
                        .themeAppear(visible)
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        // The owner is choosing new wording for this headline;
                        // keep the text as it is until then.
                        OnboardingTitle("The more you speak it, the more you beat it.")
                            .themeAppear(visible, delay: 0.2)
                        Text("Want us to send this verse back to you through the day?")
                            .themeText(.body)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .themeAppear(visible, delay: 0.6)
                    }
                    schedule
                        .themeAppear(visible, delay: 1.0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.Space.screen)
                .padding(.top, OnboardingMetrics.top)
                .padding(.bottom, Theme.Space.l)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: Theme.Space.xs) {
                GoldButton(title: String(localized: "Yes, send it to me"), isLoading: model.isRequestingReminders) {
                    Task { await model.decideReminders(allow: true) }
                }
                QuietButton(title: String(localized: "Not now"), style: .plain) {
                    Task { await model.decideReminders(allow: false) }
                }
                .disabled(model.isRequestingReminders)
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.bottom, Theme.Space.screenBottom)
            .themeAppear(visible, delay: 1.3)
        }
        .onAppear { visible = true }
    }

    private var schedule: some View {
        let times = model.reminderPreviewMinutes
        return VStack(alignment: .leading, spacing: Theme.Space.m) {
            Text("\(times.count) times a day, more around \(model.resolvedHardestTime.reminderPhrase)")
                .themeText(.bodyEmphasis)
                .foregroundStyle(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                ForEach(times, id: \.self) { minutes in
                    HStack(spacing: Theme.Space.s) {
                        Image(systemName: "bell.fill")
                            .font(Theme.Fonts.ui(13, weight: .semibold))
                            .foregroundStyle(Theme.Colors.goldText)
                            .frame(width: Theme.Space.xl, height: Theme.Space.xl)
                            .premiumGlass(in: Circle())
                            .accessibilityHidden(true)
                        Text(Self.timeLabel(minutes))
                            .themeText(.bodyEmphasis)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .monospacedDigit()
                        Spacer(minLength: 0)
                    }
                }
            }
            if let answer = model.answer {
                Rectangle()
                    .fill(Theme.Colors.hairline)
                    .frame(height: 1)
                    .accessibilityHidden(true)
                Text("\u{201C}\(answer.declaration)\u{201D}")
                    .themeText(.callout)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .premiumGlass(cornerRadius: Theme.Radius.large)
        .accessibilityElement(children: .combine)
    }

    /// "8:00 AM" or "08:00", following the user's clock setting.
    static func timeLabel(_ minutesAfterMidnight: Int) -> String {
        var components = DateComponents()
        components.hour = minutesAfterMidnight / 60
        components.minute = minutesAfterMidnight % 60
        let date = Calendar.current.date(from: components) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
}
