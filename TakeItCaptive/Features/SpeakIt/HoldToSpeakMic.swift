import SwiftUI

/// The mic moment, ported from SpeakLife's `HoldToDeclareButton`
/// (BurstDeclarationStage.swift) in gold.
///
/// Press and hold while speaking the declaration out loud, then let go. A
/// ring fills at the pace of the line; a release after the minimum hold counts
/// as spoken and fires a firm haptic and a gold burst. A shorter press only
/// shows a gentle hint. Nothing is recorded: this control never touches the
/// microphone, it only measures the hold.
///
/// Driven by a zero-distance `DragGesture` rather than `onLongPressGesture`,
/// for the reason SpeakLife gives: a long press completes at its minimum and
/// stops reporting, and the release is the signal this control is built on.
///
/// Reused by onboarding's "Beat it" screen. Screens that use it should also
/// offer a typed alternative (SpeakItView's "I spoke it" button).
struct HoldToSpeakMic: View {

    let declaration: String
    /// Called once per counted release with the hold duration in milliseconds.
    let onSpoken: (Int) -> Void

    /// The shortest hold that counts as spoken.
    static let minimumHold: TimeInterval = 1.2

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isPressing = false
    @State private var pressStart: Date?
    @State private var progress: CGFloat = 0
    @State private var pulse = false
    @State private var reachedMinimum = false
    @State private var isFull = false
    @State private var showShortHint = false
    @State private var burstID = 0
    /// The minimum-hold and full-charge beats. Cancelled on release.
    @State private var chargeTask: Task<Void, Never>?

    private let size: CGFloat = 132

    init(declaration: String, onSpoken: @escaping (Int) -> Void) {
        self.declaration = declaration
        self.onSpoken = onSpoken
    }

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                if !reduceMotion {
                    pulseRings
                }

                // Track.
                Circle()
                    .stroke(Theme.Colors.goldDim.opacity(0.35), lineWidth: 6)
                    .frame(width: size + 26, height: size + 26)

                // The charge: fills at the pace of the line.
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Theme.Colors.gold, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: size + 26, height: size + 26)
                    .shadow(color: Theme.Colors.gold.opacity(isPressing ? 0.6 : 0), radius: 10)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Theme.Colors.gold, Theme.Colors.goldDim],
                            center: .center,
                            startRadius: 4,
                            endRadius: size * 0.6
                        )
                    )
                    .frame(width: size, height: size)
                    .shadow(color: Theme.Colors.gold.opacity(isPressing ? 0.55 : 0.25),
                            radius: isPressing ? 24 : 12)

                Image(systemName: isFull ? "checkmark" : "mic.fill")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundColor(Theme.Colors.night)
                    .accessibilityHidden(true)

                MicBurst(trigger: burstID, reduceMotion: reduceMotion)
            }
            .frame(width: size + 80, height: size + 80)
            .scaleEffect(isPressing ? 1.06 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isPressing)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !isPressing else { return }
                        begin()
                    }
                    .onEnded { _ in
                        guard isPressing else { return }
                        end()
                    }
            )
            .opacity(isEnabled ? 1 : 0.5)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Hold to speak it")
            .accessibilityValue(declaration)
            .accessibilityHint("Hold while you speak the declaration out loud, then let go.")
            .accessibilityAction(named: Text("I spoke it")) {
                guard isEnabled else { return }
                onSpoken(0)
            }

            Text(hint)
                .font(Theme.Fonts.ui(15, weight: .medium))
                .foregroundColor(isPressing || showShortHint ? Theme.Colors.gold : Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .animation(.easeInOut(duration: 0.2), value: hint)
                .accessibilityHidden(true)
        }
        .onDisappear { reset() }
    }

    // MARK: - Pieces

    private var pulseRings: some View {
        ZStack {
            ForEach(0..<2, id: \.self) { ring in
                Circle()
                    .stroke(Theme.Colors.gold.opacity(ring == 0 ? 0.45 : 0.25), lineWidth: 2)
                    .frame(width: size, height: size)
                    .scaleEffect(isPressing && pulse ? 1.55 + CGFloat(ring) * 0.2 : 1)
                    .opacity(isPressing && pulse ? 0 : (isPressing ? 1 : 0))
                    .animation(
                        isPressing
                            ? .easeOut(duration: 1.1).repeatForever(autoreverses: false).delay(Double(ring) * 0.4)
                            : .easeOut(duration: 0.2),
                        value: pulse
                    )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var hint: String {
        if isFull { return "Let go when you're done." }
        if isPressing { return reachedMinimum ? "Keep speaking. Take as long as you need." : "Speak it out loud…" }
        if showShortHint { return "Hold the mic while you speak it." }
        return "Hold the mic and speak it out loud"
    }

    /// How long the ring takes to fill: paced off the line, about three words
    /// a second, never shorter than the minimum hold.
    private var chargeDuration: Double {
        let words = declaration.split(whereSeparator: { $0.isWhitespace }).count
        return min(max(Double(words) / 3.0, Self.minimumHold), 10)
    }

    // MARK: - Gesture

    @MainActor
    private func begin() {
        guard isEnabled else { return }
        cancelPending()
        isPressing = true
        pressStart = Date()
        reachedMinimum = false
        isFull = false
        showShortHint = false
        pulse = false
        Haptics.soft()

        let duration = chargeDuration
        progress = 0
        withAnimation(.linear(duration: duration)) { progress = 1 }
        if !reduceMotion {
            // Flip after the press lands so the repeating animation starts.
            DispatchQueue.main.async { pulse = true }
        }

        chargeTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(Self.minimumHold * 1_000_000_000))
            guard !Task.isCancelled else { return }
            reachedMinimum = true
            Haptics.tick()

            let remaining = max(duration - Self.minimumHold, 0)
            try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
            guard !Task.isCancelled else { return }
            isFull = true
            Haptics.tick()
        }
    }

    @MainActor
    private func end() {
        let started = pressStart ?? Date()
        let heldMs = Int(Date().timeIntervalSince(started) * 1000)
        let counted = heldMs >= Int(Self.minimumHold * 1000)

        cancelPending()
        isPressing = false
        pulse = false
        pressStart = nil
        isFull = false
        reachedMinimum = false

        if counted {
            Haptics.firm()
            burstID += 1
            withAnimation(.easeOut(duration: 0.3)) { progress = 1 }
            onSpoken(heldMs)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                withAnimation(.easeOut(duration: 0.3)) { progress = 0 }
            }
        } else {
            Haptics.tick()
            withAnimation(.easeOut(duration: 0.25)) { progress = 0 }
            showShortHint = true
        }
    }

    @MainActor
    private func cancelPending() {
        chargeTask?.cancel()
        chargeTask = nil
    }

    @MainActor
    private func reset() {
        cancelPending()
        isPressing = false
        pulse = false
        pressStart = nil
        progress = 0
        isFull = false
        reachedMinimum = false
    }
}

/// Gold ring and sparks thrown out once per counted release. Adapted from
/// SpeakLife's `GoldBurst` (Views/Guard/GuardMotion.swift).
private struct MicBurst: View {
    let trigger: Int
    let reduceMotion: Bool

    @State private var fired = false
    @State private var visible = false

    private let count = 12
    private let radius: CGFloat = 110

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.Colors.gold.opacity(0.7), lineWidth: 2)
                .frame(width: 120, height: 120)
                .scaleEffect(fired ? 1.9 : 0.9)
                .opacity(visible && !fired ? 1 : 0)

            if !reduceMotion {
                ForEach(0..<count, id: \.self) { index in
                    let angle = Double(index) / Double(count) * 2 * Double.pi
                    let reach: CGFloat = index % 3 == 0 ? radius * 0.75 : radius
                    let travel: CGFloat = fired ? reach : reach * 0.35
                    Circle()
                        .fill(index % 4 == 0 ? Color.white : Theme.Colors.gold)
                        .frame(width: index.isMultiple(of: 2) ? 6 : 4,
                               height: index.isMultiple(of: 2) ? 6 : 4)
                        .offset(x: CGFloat(cos(angle)) * travel, y: CGFloat(sin(angle)) * travel)
                        .opacity(visible && !fired ? 1 : 0)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) { _, _ in
            fired = false
            visible = true
            DispatchQueue.main.async {
                withAnimation(.easeOut(duration: 0.8)) { fired = true }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
                visible = false
                fired = false
            }
        }
    }
}

#Preview {
    HoldToSpeakMic(declaration: "Fear, you have no place in me. I have peace that passes understanding.") { _ in }
        .padding()
        .background(Theme.Colors.night)
}
