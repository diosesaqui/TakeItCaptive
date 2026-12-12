//
//  ChatQuestionView.swift
//  TakeItCaptive
//
//  The chat-style question screen from the inheritance onboarding
//  (InheritanceChatScreen): the mark at the top, the last question blurred
//  with its answer in gold, the reaction to that answer typing out, then the
//  next question typing out and its choices cascading in, one soft tick each.
//
//  Single choice moves on a beat after the tap. Multiple choice shows chips
//  and a Continue button.
//

import SwiftUI

struct ChatQuestionView: View {
    struct Option: Identifiable, Equatable {
        let id: String
        let label: String
        var symbol: String? = nil

        init(id: String, label: String, symbol: String? = nil) {
            self.id = id
            self.label = label
            self.symbol = symbol
        }
    }

    /// The last question and the answer they gave, shown above.
    struct Echo: Equatable {
        let question: String
        let answer: String

        init(question: String, answer: String) {
            self.question = question
            self.answer = answer
        }
    }

    let echo: Echo?
    let reaction: String?
    let question: String
    let options: [Option]
    let allowsMultiple: Bool
    let continueTitle: String
    /// The ids picked, in the order of `options`.
    let onSubmit: ([String]) -> Void

    @State private var reactionDone = false
    @State private var questionDone = false
    @State private var revealed = 0
    @State private var picked: [String] = []
    @State private var submitted = false

    init(echo: Echo? = nil,
         reaction: String? = nil,
         question: String,
         options: [Option],
         allowsMultiple: Bool = false,
         continueTitle: String = "Continue",
         onSubmit: @escaping ([String]) -> Void) {
        self.echo = echo
        self.reaction = reaction
        self.question = question
        self.options = options
        self.allowsMultiple = allowsMultiple
        self.continueTitle = continueTitle
        self.onSubmit = onSubmit
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    ChatHeaderMark()
                    if let echo {
                        ChatEchoView(echo: echo)
                    }
                    if let reaction {
                        TypewriterText(reaction, delay: 0.35) { reactionDone = true }
                            .font(Theme.Fonts.ui(16, weight: .medium))
                            .foregroundColor(Theme.Colors.textSecondary)
                            .padding(.bottom, 10)
                    }
                    if reactionDone || reaction == nil {
                        TypewriterText(question, delay: 0.25) { questionDone = true }
                            .font(Theme.Fonts.ui(20, weight: .semibold))
                            .foregroundColor(Theme.Colors.textPrimary)
                            .padding(.bottom, 6)
                            .accessibilityAddTraits(.isHeader)
                    }
                    if allowsMultiple {
                        ChipFlow(spacing: 10) {
                            ForEach(options.indices, id: \.self) { index in
                                chip(options[index])
                                    .opacity(index < revealed ? 1 : 0)
                                    .offset(y: index < revealed ? 0 : 14)
                                    .allowsHitTesting(index < revealed)
                            }
                        }
                    } else {
                        VStack(spacing: 10) {
                            ForEach(options.indices, id: \.self) { index in
                                row(options[index])
                                    .opacity(index < revealed ? 1 : 0)
                                    .offset(y: index < revealed ? 0 : 14)
                                    .allowsHitTesting(index < revealed)
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
            .scrollBounceBehavior(.basedOnSize)

            if allowsMultiple {
                GoldButton(title: continueTitle) { submit() }
                    .disabled(picked.isEmpty)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 30)
                    .opacity(revealed >= options.count ? 1 : 0)
            }
        }
        .onChange(of: questionDone) { _, done in
            guard done else { return }
            cascade()
        }
    }

    // MARK: Choices

    private func row(_ option: Option) -> some View {
        let isSelected = picked.contains(option.id)
        return Button {
            guard picked.isEmpty else { return }
            Haptics.firm()
            picked = [option.id]
            // Let the glow land before the screen moves on.
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 350_000_000)
                submit()
            }
        } label: {
            HStack(spacing: 14) {
                if let symbol = option.symbol {
                    Image(systemName: symbol)
                        .font(Theme.Fonts.ui(16, weight: .semibold))
                        .foregroundColor(Theme.Colors.goldText)
                        .frame(width: 22)
                        .accessibilityHidden(true)
                }
                Text(option.label)
                    .font(Theme.Fonts.ui(16, weight: .medium))
                    .foregroundColor(Theme.Colors.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(optionBackground(isSelected, cornerRadius: 26))
            .scaleEffect(isSelected ? 1.02 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.65), value: isSelected)
            .contentShape(Rectangle())
        }
        .buttonStyle(GoldPressStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func chip(_ option: Option) -> some View {
        let isSelected = picked.contains(option.id)
        return Button {
            Haptics.soft()
            if let index = picked.firstIndex(of: option.id) {
                picked.remove(at: index)
            } else {
                picked.append(option.id)
            }
        } label: {
            HStack(spacing: 8) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(Theme.Fonts.ui(13, weight: .bold))
                        .foregroundColor(Theme.Colors.goldText)
                        .accessibilityHidden(true)
                }
                Text(option.label)
                    .font(Theme.Fonts.ui(15, weight: .medium))
                    .foregroundColor(Theme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .background(optionBackground(isSelected, cornerRadius: 22))
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
        }
        .buttonStyle(GoldPressStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isSelected ? "Double tap to remove" : "Double tap to add")
    }

    private func optionBackground(_ isSelected: Bool, cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(isSelected
                  ? AnyShapeStyle(LinearGradient(colors: [Theme.rgb(0x3A2C10), Theme.rgb(0x221A0B)],
                                                 startPoint: .top, endPoint: .bottom))
                  : AnyShapeStyle(Theme.Gradients.card))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Theme.Gradients.cardEdge, lineWidth: 1))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Theme.Colors.gold.opacity(isSelected ? 0.9 : 0), lineWidth: 1.5))
            .shadow(color: isSelected ? Theme.Colors.gold.opacity(0.35) : .black.opacity(0.4),
                    radius: isSelected ? 14 : 8, y: isSelected ? 0 : 4)
    }

    // MARK: Flow

    @MainActor
    private func cascade() {
        Task { @MainActor in
            for index in options.indices {
                try? await Task.sleep(nanoseconds: index == 0 ? 150_000_000 : 70_000_000)
                withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { revealed = index + 1 }
                Haptics.tick()
            }
        }
    }

    @MainActor
    private func submit() {
        guard !submitted, !picked.isEmpty else { return }
        submitted = true
        let ordered = options.map(\.id).filter { picked.contains($0) }
        onSubmit(ordered)
    }
}

// MARK: - Pieces shared by the chat screens

/// The small locked mark at the top of every chat screen, as the inheritance
/// arm keeps its gem.
struct ChatHeaderMark: View {
    var body: some View {
        CaptiveLinkMark(locked: true)
            .frame(width: 76, height: 76)
            .frame(maxWidth: .infinity)
            .padding(.top, 56)
            .padding(.bottom, 18)
    }
}

/// The last question, blurred, with its answer in gold under it.
struct ChatEchoView: View {
    let echo: ChatQuestionView.Echo

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(echo.question)
                .font(Theme.Fonts.ui(16, weight: .medium))
                .foregroundColor(Theme.Colors.textPrimary)
                .blur(radius: 1.6)
                .opacity(0.32)
                .accessibilityHidden(true)
            Text(echo.answer)
                .font(Theme.Fonts.ui(16, weight: .medium))
                .foregroundColor(Theme.Colors.goldText)
                .shadow(color: Theme.Colors.gold.opacity(0.45), radius: 9)
                .accessibilityLabel("You answered: \(echo.answer)")
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Lays chips out left to right, wrapping to a new line when a row is full.
struct ChipFlow: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            if x > 0 && x + size.width > maxWidth {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading,
                          proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
