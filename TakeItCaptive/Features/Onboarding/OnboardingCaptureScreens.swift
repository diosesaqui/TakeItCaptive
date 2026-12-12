//
//  OnboardingCaptureScreens.swift
//  TakeItCaptive
//
//  Acts 4 and 5: the first real capture and the reminder screen.
//
//    Name it and answer it: the Home prompt with their topic's example
//    thought pre-filled. It goes through the real capture service, so safety
//    runs first; a crisis entry shows the crisis screen and stops here.
//    Beat it: they speak the declaration out loud on the shared mic
//    (HoldToSpeakMic). The counter lands on 1, and 1.5 seconds later the
//    App Store rating prompt is requested.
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
                VStack(alignment: .leading, spacing: 18) {
                    ThemeEyebrow(model.answer == nil ? "NAME IT" : "ANSWER IT")
                        .themeAppear(visible)
                    if let answer = model.answer {
                        answerCard(answer)
                    } else {
                        prompt
                    }
                    if let message = model.errorMessage {
                        Text(message)
                            .font(Theme.Fonts.ui(14))
                            .foregroundColor(Theme.Colors.textSecondary)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 88)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)

            VStack(spacing: 4) {
                if model.answer == nil {
                    GoldButton(title: "Answer it", isLoading: model.isAnswering) {
                        focused = false
                        Task { await model.submitThought() }
                    }
                    .disabled(model.thoughtText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } else {
                    GoldButton(title: "Now beat it") {
                        model.advance(from: .nameIt)
                    }
                    QuietButton(title: "Change the thought") {
                        model.editThoughtAgain()
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .animation(.easeInOut(duration: 0.35), value: model.answer)
        .onAppear {
            model.prepareThought()
            visible = true
        }
    }

    /// The Home prompt, pre-filled with the example thought for their first topic.
    private var prompt: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("What thought is trying to take ground?")
                .font(Theme.Fonts.ui(26, weight: .bold))
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .themeAppear(visible, delay: 0.2)
            Text("Here's one people often name. Make it yours, or keep it.")
                .font(Theme.Fonts.ui(15))
                .foregroundColor(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .themeAppear(visible, delay: 0.5)
            TextField("", text: $model.thoughtText,
                      prompt: Text("Type the thought").foregroundColor(Theme.Colors.muted),
                      axis: .vertical)
                .font(Theme.Fonts.ui(18, weight: .medium))
                .foregroundColor(Theme.Colors.textPrimary)
                .tint(Theme.Colors.gold)
                .lineLimit(2...6)
                .focused($focused)
                .submitLabel(.done)
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.Colors.nightRaised))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(focused ? Theme.Colors.gold.opacity(0.6) : Theme.Colors.hairline, lineWidth: 1))
                .animation(.easeOut(duration: 0.25), value: focused)
                .accessibilityLabel("The thought")
                .accessibilityHint("Edit it to say it your way, then tap Answer it.")
                .themeAppear(visible, delay: 0.8)
        }
    }

    /// The real verse and declaration, labeled "It is written".
    private func answerCard(_ answer: Answer) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("\u{201C}\(answer.thought)\u{201D}")
                .font(Theme.Fonts.ui(15, weight: .medium))
                .foregroundColor(Theme.Colors.muted)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Your thought: \(answer.thought)")
            VStack(alignment: .leading, spacing: 12) {
                ThemeEyebrow("IT IS WRITTEN")
                Text(answer.pair.verseText)
                    .font(Theme.Fonts.verse(24))
                    .foregroundColor(Theme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(answer.pair.verseReference) \u{00B7} \(answer.pair.translation)")
                    .font(Theme.Fonts.ui(13, weight: .semibold))
                    .foregroundColor(Theme.Colors.goldText)
            }
            .accessibilityElement(children: .combine)
            Rectangle()
                .fill(Theme.Colors.hairline)
                .frame(height: 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text("SPEAK THIS")
                    .font(Theme.Fonts.ui(12, weight: .semibold))
                    .kerning(1.4)
                    .foregroundColor(Theme.Colors.textSecondary)
                Text(answer.declaration)
                    .font(Theme.Fonts.declaration(22))
                    .foregroundStyle(Theme.Gradients.goldText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themeCard()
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

    init(model: OnboardingViewModel) { self.model = model }

    private var isSpoken: Bool { model.spoken != nil }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    ThemeEyebrow("BEAT IT")
                        .themeAppear(visible)
                    Text(isSpoken ? "Taken captive." : "Speak it out loud.")
                        .font(Theme.Fonts.ui(26, weight: .bold))
                        .foregroundColor(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                        .themeAppear(visible, delay: 0.2)
                    if let answer = model.answer {
                        Text(answer.declaration)
                            .font(Theme.Fonts.declaration(24))
                            .foregroundStyle(Theme.Gradients.goldText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .themeAppear(visible, delay: 0.5)
                    }
                    if isSpoken {
                        spokenMoment
                    }
                    if let message = model.errorMessage {
                        Text(message)
                            .font(Theme.Fonts.ui(14))
                            .foregroundColor(Theme.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 28)
                .padding(.top, 88)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)

            bottom
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
        }
        .onAppear { visible = true }
        .onChange(of: model.spoken) { _, spoken in
            guard let spoken else { return }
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
            GoldButton(title: "Continue") {
                model.advance(from: .beatIt)
            }
            .opacity(landed || model.errorMessage != nil ? 1 : 0)
            .disabled(!(landed || model.errorMessage != nil))
        } else if let answer = model.answer {
            VStack(spacing: 6) {
                HoldToSpeakMic(declaration: answer.declaration) { holdDurationMs in
                    Task { await model.completeSpoken(holdDurationMs: holdDurationMs) }
                }
                .disabled(model.isSavingSpoken)
                // The tap alternative for anyone who can't hold the mic. The
                // speaking is still out loud; nothing is recorded either way.
                QuietButton(title: "I said it out loud") {
                    Task { await model.completeSpoken(holdDurationMs: 0) }
                }
                .disabled(model.isSavingSpoken)
            }
        } else {
            // No answer to speak (should not happen): don't strand them.
            GoldButton(title: "Continue") {
                model.advance(from: .beatIt)
            }
        }
    }

    private var spokenMoment: some View {
        VStack(spacing: 10) {
            RollingCounter(value: counter, font: Theme.Fonts.ui(72, weight: .bold),
                           accessibilityUnit: counter == 1 ? "thought taken captive" : "declarations spoken") {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { landed = true }
                requestReviewSoon()
            }
            .foregroundStyle(Theme.Gradients.goldText)
            .shadow(color: Theme.Colors.gold.opacity(landed ? 0.55 : 0.2), radius: landed ? 22 : 8)
            .scaleEffect(landed ? 1.06 : 1)
            Text("That's how Jesus did it.")
                .font(Theme.Fonts.ui(20, weight: .semibold))
                .foregroundColor(Theme.Colors.textPrimary)
                .opacity(landed ? 1 : 0)
                .animation(.easeOut(duration: 0.5), value: landed)
        }
        .padding(.top, 8)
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
                VStack(alignment: .leading, spacing: 18) {
                    ThemeEyebrow("SPEAK IT AGAIN")
                        .themeAppear(visible)
                    Text("The more you speak it, the more you answer it.")
                        .font(Theme.Fonts.ui(26, weight: .bold))
                        .foregroundColor(Theme.Colors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .themeAppear(visible, delay: 0.2)
                    Text("Want us to send this verse back to you through the day?")
                        .font(Theme.Fonts.ui(17, weight: .medium))
                        .foregroundColor(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .themeAppear(visible, delay: 0.6)
                    schedule
                        .themeAppear(visible, delay: 1.0)
                }
                .padding(.horizontal, 24)
                .padding(.top, 88)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: 4) {
                GoldButton(title: "Yes, send it to me", isLoading: model.isRequestingReminders) {
                    Task { await model.decideReminders(allow: true) }
                }
                QuietButton(title: "Not now") {
                    Task { await model.decideReminders(allow: false) }
                }
                .disabled(model.isRequestingReminders)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .themeAppear(visible, delay: 1.3)
        }
        .onAppear { visible = true }
    }

    private var schedule: some View {
        let times = model.reminderPreviewMinutes
        return VStack(alignment: .leading, spacing: 14) {
            Text("\(times.count) times a day, more around \(model.resolvedHardestTime.reminderPhrase)")
                .font(Theme.Fonts.ui(15, weight: .semibold))
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(times, id: \.self) { minutes in
                HStack(spacing: 12) {
                    Image(systemName: "bell.fill")
                        .font(Theme.Fonts.ui(13, weight: .semibold))
                        .foregroundColor(Theme.Colors.goldText)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Theme.Colors.gold.opacity(0.14)))
                        .accessibilityHidden(true)
                    Text(Self.timeLabel(minutes))
                        .font(Theme.Fonts.ui(16, weight: .medium))
                        .foregroundColor(Theme.Colors.textPrimary)
                    Spacer(minLength: 0)
                }
            }
            if let answer = model.answer {
                Text("\u{201C}\(answer.declaration)\u{201D}")
                    .font(Theme.Fonts.ui(14))
                    .foregroundColor(Theme.Colors.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themeCard()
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
