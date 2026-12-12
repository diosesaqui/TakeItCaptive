//
//  RollingCounter.swift
//  TakeItCaptive
//
//  The rolling number from the inheritance onboarding's counter screens
//  (Opal's bad-news and good-news numbers). The first value shows as is;
//  every later change rolls there one step at a time, up or down, with a
//  soft tick per step and a firm landing. Big jumps roll in about 40 steps,
//  so 30 rolls as fast as 3,000. Reduce Motion jumps straight there.
//
//  To roll up from zero on appear, start `value` at 0 and set the target
//  a moment later.
//

import SwiftUI

struct RollingCounter: View {
    let value: Int
    let font: Font
    var ticks: Bool = true
    /// What VoiceOver reads in place of the bare number, already localized
    /// with its plural from the String Catalog: "12 declarations spoken".
    var accessibilityText: String? = nil
    var onLanded: (() -> Void)? = nil

    @State private var shown: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(value: Int, font: Font, ticks: Bool = true,
         accessibilityText: String? = nil, onLanded: (() -> Void)? = nil) {
        self.value = value
        self.font = font
        self.ticks = ticks
        self.accessibilityText = accessibilityText
        self.onLanded = onLanded
    }

    var body: some View {
        let current = shown ?? value
        Text(current.formatted())
            .font(font)
            .monospacedDigit()
            .contentTransition(.numericText(value: Double(current)))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText ?? value.formatted())
            .task(id: value) { await roll(to: value) }
    }

    @MainActor
    private func roll(to target: Int) async {
        guard let start = shown else {
            shown = target
            return
        }
        guard start != target else { return }
        if reduceMotion {
            shown = target
            land()
            return
        }
        let distance = abs(target - start)
        let direction = target > start ? 1 : -1
        let step = max(1, distance / 40)
        let steps = max(1, distance / step)
        // About 1.6 seconds in all, never faster than 40 ms a step.
        let stepNanos = UInt64(max(40, 1600 / steps)) * 1_000_000
        if ticks { Haptics.prepare() }
        var current = start
        while current != target {
            try? await Task.sleep(nanoseconds: stepNanos)
            if Task.isCancelled { return }
            let next = current + direction * step
            current = direction > 0 ? min(next, target) : max(next, target)
            withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { shown = current }
            if ticks { Haptics.tick() }
        }
        land()
    }

    @MainActor
    private func land() {
        if ticks { Haptics.firm() }
        onLanded?()
    }
}

/// The line under a big counter: "declaration spoken" / "declarations spoken".
///
/// One and many are two top-level strings, not one plural entry, because the
/// line leaves the number out — the number is the counter above it — and a
/// plural variation has to name its own number. That makes the choice ours:
/// English and Spanish both switch at exactly one, which is all the app ships.
struct CounterCaption: View {
    let count: Int

    var body: some View {
        caption
            .themeText(.caption)
            .foregroundColor(Theme.Colors.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var caption: some View {
        if count == 1 {
            Text("declaration spoken",
                 comment: "Line under the big counter when it reads 1. The number is above it, so this leaves the number out.")
        } else {
            Text("declarations spoken",
                 comment: "Line under the big counter when it reads anything but 1. The number is above it, so this leaves the number out.")
        }
    }
}
