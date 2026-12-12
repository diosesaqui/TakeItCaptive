//
//  ReviewingView.swift
//  TakeItCaptive
//
//  The "Reviewing your responses" screen from the inheritance onboarding
//  (InheritanceReviewScreen): a reaction to the last answer, a gold progress
//  bar that fills with a soft pulse under the thumb, a summary of what they
//  told us, then the closing line. Moves on by itself a beat after the
//  closing line finishes typing.
//

import SwiftUI

struct ReviewingView: View {
    let echo: ChatQuestionView.Echo?
    let reaction: String?
    let summary: String?
    /// "I can help with that, {name}."
    let closingLine: String
    let onDone: () -> Void

    @State private var progress = 0.0
    @State private var showsSummary = false
    @State private var summaryDone = false
    @State private var done = false

    init(echo: ChatQuestionView.Echo? = nil,
         reaction: String? = nil,
         summary: String? = nil,
         closingLine: String,
         onDone: @escaping () -> Void) {
        self.echo = echo
        self.reaction = reaction
        self.summary = summary
        self.closingLine = closingLine
        self.onDone = onDone
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                ChatHeaderMark()
                if let echo {
                    ChatEchoView(echo: echo)
                }
                if let reaction {
                    TypewriterText(reaction, delay: 0.3)
                        .themeText(.bodyEmphasis)
                        .foregroundColor(Theme.Colors.textSecondary)
                }
                TypewriterText(String(localized: "Reviewing your responses\u{2026}"), delay: 1.6)
                    .themeText(.bodyEmphasis)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .padding(.top, 10)
                progressBar
                if showsSummary, let summary {
                    TypewriterText(summary, delay: 0.1) { summaryDone = true }
                        .themeText(.bodyEmphasis)
                        .foregroundColor(Theme.Colors.textSecondary)
                        .padding(.top, 10)
                }
                if summaryDone {
                    TypewriterText(closingLine, delay: 0.3) { finishSoon() }
                        .themeText(.headline)
                        .foregroundColor(Theme.Colors.textPrimary)
                        .padding(.top, 6)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.bottom, Theme.Space.xxl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .task { await run() }
    }

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.Colors.nightRaised)
                    .overlay(Capsule().strokeBorder(Theme.Colors.hairline, lineWidth: 1))
                Capsule()
                    .fill(LinearGradient(colors: [Theme.Colors.goldLight, Theme.Colors.bubbleGold, Theme.Colors.goldDeep],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * progress)
                    .shadow(color: Theme.Colors.gold.opacity(0.6), radius: 6)
            }
        }
        .frame(height: 6)
        .accessibilityElement()
        .accessibilityLabel("Reviewing your responses")
        .accessibilityValue(progress.formatted(.percent.precision(.fractionLength(0))))
    }

    @MainActor
    private func run() async {
        try? await Task.sleep(nanoseconds: 2_400_000_000)
        if Task.isCancelled { return }
        withAnimation(.easeInOut(duration: 2.4)) { progress = 1 }
        Haptics.prepare()
        for _ in 0..<8 {
            try? await Task.sleep(nanoseconds: 300_000_000)
            if Task.isCancelled { return }
            Haptics.tick()
        }
        Haptics.success()
        try? await Task.sleep(nanoseconds: 300_000_000)
        if summary == nil {
            summaryDone = true
        } else {
            showsSummary = true
        }
    }

    @MainActor
    private func finishSoon() {
        guard !done else { return }
        done = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            onDone()
        }
    }
}
