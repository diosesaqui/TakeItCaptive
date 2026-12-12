//
//  TypewriterText.swift
//  TakeItCaptive
//
//  Text that types itself out with a soft haptic tick under the thumb, from
//  the inheritance onboarding (InheritanceTypewriter). The untyped remainder
//  is laid out but clear, so the paragraph never reflows while it types.
//  Tap to show the rest at once. Reduce Motion shows it whole. VoiceOver
//  always reads the whole line.
//
//  Style it like Text: `.font`, `.foregroundColor`, `.multilineTextAlignment`.
//

import SwiftUI

struct TypewriterText: View {
    let text: String
    let charactersPerSecond: Double
    let hapticTicks: Bool
    /// Seconds to wait before typing starts.
    let delay: Double
    let onFinished: (() -> Void)?

    @State private var shown = 0
    @State private var finished = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ text: String,
         charactersPerSecond: Double = 32,
         hapticTicks: Bool = true,
         delay: Double = 0,
         onFinished: (() -> Void)? = nil) {
        self.text = text
        self.charactersPerSecond = max(charactersPerSecond, 1)
        self.hapticTicks = hapticTicks
        self.delay = delay
        self.onFinished = onFinished
    }

    var body: some View {
        let characters = Array(text)
        let count = min(shown, characters.count)
        let visible = String(characters.prefix(count))
        let rest = String(characters.dropFirst(count))
        (Text(visible) + Text(rest).foregroundColor(.clear))
            .fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle())
            .onTapGesture { completeNow() }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isStaticText)
            .task(id: text) { await typeOut(characters) }
    }

    @MainActor
    private func typeOut(_ characters: [Character]) async {
        shown = 0
        finished = false
        if reduceMotion || characters.isEmpty {
            completeNow()
            return
        }
        if delay > 0 {
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        }
        if Task.isCancelled || finished { return }
        if hapticTicks { Haptics.prepare() }
        // Two characters a beat reads as typing, not crawling.
        let beat = 2.0 / charactersPerSecond
        var index = shown
        while index < characters.count {
            if Task.isCancelled || finished { return }
            index = min(index + 2, characters.count)
            shown = index
            if hapticTicks && index % 6 == 0 { Haptics.tick() }
            let last = characters[index - 1]
            // A breath at the end of a sentence.
            let pause = (last == "." || last == "?" || last == "!") && index < characters.count ? beat * 5 : beat
            try? await Task.sleep(nanoseconds: UInt64(pause * 1_000_000_000))
        }
        completeNow()
    }

    @MainActor
    private func completeNow() {
        shown = Array(text).count
        guard !finished else { return }
        finished = true
        onFinished?()
    }
}
