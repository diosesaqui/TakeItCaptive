import SwiftUI
import UIKit
import StoreKit
import CaptiveCore

/// "Taken captive": the thought visibly breaks up and drifts away while the
/// counter ticks up to the new total. The shareable moment.
struct CapturedView: View {

    @EnvironmentObject private var router: AppRouter
    @StateObject private var model: CapturedViewModel
    @Environment(\.requestReview) private var requestReview
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var displayedTotal: Int
    @State private var breaking = false
    @State private var showTitle = false
    @State private var showFooter = false

    @MainActor
    init(result: SpokenResult, env: AppEnvironment) {
        _model = StateObject(wrappedValue: CapturedViewModel(result: result, analytics: env.analytics))
        _displayedTotal = State(initialValue: max(result.totalSpoken - 1, 0))
    }

    var body: some View {
        ZStack {
            Theme.Colors.night.ignoresSafeArea()

            RadialGradient(
                colors: [Theme.Colors.gold.opacity(breaking ? 0.18 : 0.04), .clear],
                center: .center,
                startRadius: 10,
                endRadius: 360
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .animation(.easeInOut(duration: 1.0), value: breaking)

            VStack(spacing: 28) {
                Spacer(minLength: 24)

                ZStack {
                    BreakingThoughtText(text: model.result.record.text,
                                        breaking: breaking,
                                        reduceMotion: reduceMotion)
                        .accessibilityHidden(true)

                    Text("Taken captive")
                        .font(Theme.Fonts.verse(38))
                        .foregroundColor(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .opacity(showTitle ? 1 : 0)
                        .scaleEffect(showTitle || reduceMotion ? 1 : 0.92)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, 28)

                VStack(spacing: 4) {
                    RollingCounter(value: displayedTotal, font: Theme.Fonts.ui(56, weight: .bold))
                        .foregroundColor(Theme.Colors.gold)
                    Text(displayedTotal == 1 ? "declaration spoken" : "declarations spoken")
                        .font(Theme.Fonts.ui(14))
                        .foregroundColor(Theme.Colors.textSecondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(model.result.totalSpoken) declarations spoken")

                Spacer(minLength: 24)

                footer
                    .opacity(showFooter ? 1 : 0)
                    .allowsHitTesting(showFooter)
            }
            .padding(.bottom, 16)
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task { await play() }
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 16) {
            if let placement = model.bridgePlacement {
                SpeakLifeBridgeCard(placement: placement)
                    .padding(.horizontal, 20)
                    .onAppear { model.bridgeCardShown() }
            }

            GoldButton(title: "Done") {
                router.popToRoot()
            }
            .accessibilityHint("Returns to the home screen.")
            .padding(.horizontal, 24)
        }
    }

    // MARK: - Schedule

    /// Runs inside `.task`, so it stops if the screen goes away.
    @MainActor
    private func play() async {
        guard !breaking else { return }

        await pause(0.5)
        guard !Task.isCancelled else { return }
        Haptics.firm()
        withAnimation(reduceMotion ? .easeOut(duration: 0.4) : .easeIn(duration: 0.9)) {
            breaking = true
        }

        await pause(0.4)
        guard !Task.isCancelled else { return }
        displayedTotal = model.result.totalSpoken

        await pause(0.6)
        guard !Task.isCancelled else { return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { showTitle = true }
        UIAccessibility.post(notification: .announcement,
                             argument: "Taken captive. \(model.result.totalSpoken) declarations spoken.")

        await pause(0.5)
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.4)) { showFooter = true }

        // Once the screen has settled.
        await pause(1.0)
        guard !Task.isCancelled else { return }
        if model.takeReviewPlacement() != nil {
            requestReview()
        }
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}

// MARK: - Breaking thought

/// The thought set as letters that drift, tumble and blur out when `breaking`
/// turns true. Long thoughts break up word by word instead, to keep the view
/// count sane. Under Reduce Motion it simply fades.
private struct BreakingThoughtText: View {

    let text: String
    let breaking: Bool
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
                .font(Theme.Fonts.ui(22))
                .foregroundColor(Theme.Colors.chainGrey)
                .multilineTextAlignment(.center)
                .opacity(breaking ? 0 : 1)
        } else {
            let words = self.words
            let total = max(words.reduce(0) { $0 + $1.count }, 1)
            WrapLayout(spacing: 7, lineSpacing: 6) {
                ForEach(Array(words.enumerated()), id: \.offset) { _, pieces in
                    HStack(spacing: 0) {
                        ForEach(pieces) { piece in
                            Text(piece.text)
                                .font(Theme.Fonts.ui(22))
                                .foregroundColor(Theme.Colors.chainGrey)
                                .modifier(Drift(index: piece.id, total: total, active: breaking))
                        }
                    }
                }
            }
        }
    }
}

/// One piece drifting away: a fixed pseudo-random direction per index so the
/// break-up looks scattered but never jumps between renders.
private struct Drift: ViewModifier {
    let index: Int
    let total: Int
    let active: Bool

    private func noise(_ seed: Double) -> Double {
        let value = sin(Double(index + 1) * seed) * 43_758.5453
        return value - floor(value)
    }

    func body(content: Content) -> some View {
        let horizontal = CGFloat(noise(12.9898) - 0.5) * 80
        let vertical = -CGFloat(24 + noise(78.233) * 70)
        let spin = (noise(39.425) - 0.5) * 70
        let delay = Double(index) / Double(total) * 0.6
        return content
            .offset(x: active ? horizontal : 0, y: active ? vertical : 0)
            .rotationEffect(.degrees(active ? spin : 0))
            .blur(radius: active ? 6 : 0)
            .opacity(active ? 0 : 1)
            .animation(.easeIn(duration: 0.9).delay(delay), value: active)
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
