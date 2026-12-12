import SwiftUI
import UIKit
import CaptiveCore

/// "Taken captive", the signature moment and the one people film. The
/// moment alone, centered, with room around it:
///
///   0.35 s  the thought dissolves: letters warm toward gold, drift up, blur
///           and fade, staggered in reading order; the mark's gold bubble
///           rises in front of its cloud
///   0.55 s  a soft gold bloom rises behind the counter
///   0.95 s  the counter rolls up to the new total; the capture haptic lands
///           with it and the number gives a small pop
///   1.35 s  "Taken captive." in Playfair takes the thought's place
///   1.90 s  the SpeakLife bridge card (when due) and Done
///
/// About 2.3 s in all. The answer's three parts are not repeated here: they
/// were on the Answer and Speak it screens. The rating prompt, when earned,
/// is requested by Home after Done, never over this screen. Under Reduce
/// Motion the same beats play as plain fades, with no drift, rise, roll or
/// pop.
struct CapturedView: View {

    @EnvironmentObject private var router: AppRouter
    @StateObject private var model: CapturedViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var displayedTotal: Int
    @State private var markRevealed = false
    @State private var dissolving = false
    @State private var bloom = false
    @State private var counterPop = false
    @State private var showTitle = false
    @State private var showFooter = false

    @MainActor
    init(result: SpokenResult) {
        _model = StateObject(wrappedValue: CapturedViewModel(result: result))
        _displayedTotal = State(initialValue: max(result.totalSpoken - 1, 0))
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    // The cloud waits; the gold bubble rises as the thought
                    // dissolves. Silent: the one capture haptic lands with
                    // the counter.
                    CaptiveMark(revealed: markRevealed, glow: true, haptic: false)
                        .frame(width: 120, height: 120)

                    ZStack {
                        DissolvingThoughtText(text: model.result.record.text,
                                              dissolving: dissolving,
                                              reduceMotion: reduceMotion)
                            .accessibilityHidden(true)

                        Text("Taken captive.")
                            .themeText(.display)
                            .foregroundColor(Theme.Colors.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .themeAppear(showTitle)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityHidden(!showTitle)
                    }
                    .padding(.top, Theme.Space.xl)
                    .padding(.horizontal, Theme.Space.screen)

                    counter
                        .padding(.top, Theme.Space.xl)

                    if let placement = model.bridgePlacement {
                        SpeakLifeBridgeCard(placement: placement)
                            .padding(.top, Theme.Space.xxl)
                            .padding(.horizontal, Theme.Space.screen)
                            .themeAppear(showFooter)
                            .allowsHitTesting(showFooter)
                            .onAppear { model.bridgeCardShown() }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Space.xl)
                // Vertically centered when it fits, scrolling when it doesn't.
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .pinnedActions {
            GoldButton(title: String(localized: "Done")) {
                // Home asks for the rating, if this capture earned one, once
                // it is back on screen.
                router.popToRoot(requestingReview: model.takeReviewPlacement())
            }
            .accessibilityHint("Returns to the home screen.")
            .themeAppear(showFooter)
            .allowsHitTesting(showFooter)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .premiumBackground(glow: 1)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task { await play() }
    }

    // MARK: - Counter

    /// The number and its one line ("declarations spoken").
    private var counter: some View {
        VStack(spacing: Theme.Space.xxs) {
            Text(displayedTotal.formatted())
                .themeText(.counter)
                .foregroundStyle(Theme.Gradients.goldText)
                .contentTransition(reduceMotion ? ContentTransition.identity : ContentTransition.numericText(value: Double(displayedTotal)))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .shadow(color: Theme.Colors.gold.opacity(bloom ? 0.5 : 0.2), radius: bloom ? 24 : 12)
                .scaleEffect(counterPop ? 1.08 : 1)

            Text("counter.caption \(displayedTotal)",
                 comment: "Under the big counter: 'declaration spoken' / 'declarations spoken'. The number is shown above, so the value leaves it out.")
                .themeText(.caption)
                .foregroundColor(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Theme.Space.screen)
        // The bloom glows behind without taking any room in the layout.
        .background {
            CaptureBloom(active: bloom, reduceMotion: reduceMotion)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(model.result.totalSpoken) declarations spoken"))
    }

    // MARK: - Schedule

    /// Runs inside `.task`, so it stops if the screen goes away.
    @MainActor
    private func play() async {
        guard !dissolving else { return }

        await pause(0.35)
        guard !Task.isCancelled else { return }
        withAnimation(reduceMotion ? Animation.easeOut(duration: 0.4) : nil) {
            // Each letter carries its own staggered animation (see Drift).
            dissolving = true
        }
        // The mark animates its own rise.
        markRevealed = true

        await pause(0.2)
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: reduceMotion ? 0.4 : 0.9)) { bloom = true }

        await pause(0.4)
        guard !Task.isCancelled else { return }
        if reduceMotion {
            displayedTotal = model.result.totalSpoken
        } else {
            withAnimation(Theme.Motion.land) { displayedTotal = model.result.totalSpoken }
        }

        // The landing: one capture haptic and a small pop.
        await pause(reduceMotion ? 0 : 0.18)
        guard !Task.isCancelled else { return }
        Haptics.capture()
        if !reduceMotion {
            withAnimation(Theme.Motion.press) { counterPop = true }
            await pause(0.22)
            withAnimation(Theme.Motion.land) { counterPop = false }
        }

        await pause(0.2)
        guard !Task.isCancelled else { return }
        showTitle = true
        UIAccessibility.post(notification: .announcement,
                             argument: String(localized: "Taken captive. \(model.result.totalSpoken) declarations spoken."))

        await pause(0.55)
        guard !Task.isCancelled else { return }
        showFooter = true
    }

    private func pause(_ seconds: Double) async {
        guard seconds > 0 else { return }
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}

// MARK: - Bloom

/// The soft gold light that rises behind the counter: a wide warm wash with
/// a brighter core. Under Reduce Motion it only fades in.
private struct CaptureBloom: View {
    let active: Bool
    let reduceMotion: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Theme.Colors.bubbleGold.opacity(0.36),
                                              Theme.Colors.gold.opacity(0.12),
                                              Theme.Colors.gold.opacity(0)],
                                     center: .center,
                                     startRadius: 0,
                                     endRadius: 190))
                .frame(width: 380, height: 380)

            Circle()
                .fill(RadialGradient(colors: [Theme.Colors.goldLight.opacity(0.45),
                                              Theme.Colors.goldLight.opacity(0)],
                                     center: .center,
                                     startRadius: 0,
                                     endRadius: 80))
                .frame(width: 160, height: 160)
        }
        .scaleEffect(active || reduceMotion ? 1 : 0.45)
        .offset(y: active || reduceMotion ? 0 : 80)
        .opacity(active ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Dissolving thought

/// The thought set as letters that warm toward gold, drift up, blur and fade
/// when `dissolving` turns true, staggered in reading order. Long thoughts
/// break up word by word instead, to keep the view count sane. Under Reduce
/// Motion it simply fades.
private struct DissolvingThoughtText: View {

    let text: String
    let dissolving: Bool
    let reduceMotion: Bool

    private struct Piece: Identifiable {
        let id: Int
        let text: String
    }

    /// Words, each made of pieces (letters, or the whole word for long text).
    private var words: [[Piece]] {
        let byLetter = text.count <= 160
        var index = 0
        var result: [[Piece]] = []
        for word in text.split(whereSeparator: { $0.isWhitespace }) {
            var pieces: [Piece] = []
            if byLetter {
                for character in word {
                    pieces.append(Piece(id: index, text: String(character)))
                    index += 1
                }
            } else {
                pieces.append(Piece(id: index, text: String(word)))
                index += 1
            }
            result.append(pieces)
        }
        return result
    }

    var body: some View {
        if reduceMotion {
            Text(text)
                .themeText(.headline)
                .foregroundColor(Theme.Colors.thought)
                .multilineTextAlignment(.center)
                .opacity(dissolving ? 0 : 1)
        } else {
            let words = self.words
            let total = max(words.reduce(0) { $0 + $1.count }, 1)
            WrapLayout(spacing: 6, lineSpacing: Theme.Space.xs) {
                ForEach(Array(words.enumerated()), id: \.offset) { _, pieces in
                    HStack(spacing: 0) {
                        ForEach(pieces) { piece in
                            Text(piece.text)
                                .font(ThemeTextStyle.headline.font)
                                .modifier(Drift(index: piece.id, total: total, active: dissolving))
                        }
                    }
                }
            }
        }
    }
}

/// One piece rising away: a fixed pseudo-random drift per index so the
/// dissolve looks scattered but never jumps between renders.
private struct Drift: ViewModifier {
    let index: Int
    let total: Int
    let active: Bool

    private func noise(_ seed: Double) -> Double {
        let value = sin(Double(index + 1) * seed) * 43_758.5453
        return value - floor(value)
    }

    func body(content: Content) -> some View {
        let horizontal = CGFloat(noise(12.9898) - 0.5) * 60
        let vertical = -CGFloat(44 + noise(78.233) * 86)
        let spin = (noise(39.425) - 0.5) * 40
        // Reading order, spread over 0.45 s.
        let delay = Double(index) / Double(max(total - 1, 1)) * 0.45
        return content
            .foregroundColor(active ? Theme.Colors.goldLight : Theme.Colors.thought)
            .scaleEffect(active ? 1.15 : 1)
            .offset(x: active ? horizontal : 0, y: active ? vertical : 0)
            .rotationEffect(.degrees(active ? spin : 0))
            .blur(radius: active ? 8 : 0)
            .opacity(active ? 0 : 1)
            .animation(.easeIn(duration: 0.8).delay(delay), value: active)
    }
}

/// Lays pieces out in centred, wrapping lines.
private struct WrapLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 6

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let rows = arrange(maxWidth: maxWidth, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.reduce(CGFloat(0)) { $0 + $1.height }
            + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: min(width, maxWidth), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(maxWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX + max((bounds.width - row.width) / 2, 0)
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private func arrange(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if needed > maxWidth && !current.indices.isEmpty {
                rows.append(current)
                current = Row(indices: [index], width: size.width, height: size.height)
            } else {
                current.indices.append(index)
                current.width = needed
                current.height = max(current.height, size.height)
            }
        }
        if !current.indices.isEmpty {
            rows.append(current)
        }
        return rows
    }
}
