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
///
/// Look: a gold core inside a ring of glass. At rest a soft gold glow
/// breathes behind it; under the thumb the ring fills with gold at the pace
/// of the line. Haptics: a selection tick on press, a tick when the hold
/// starts to count, the capture haptic on a counted release. Reduce Motion
/// keeps the ring fill (it is information) and drops the breathing, the
/// pulse, the press scale and the sparks.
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

    /// The gold core's diameter.
    private let size: CGFloat
    /// The charge ring's diameter.
    private var ringSize: CGFloat { size + 26 }

    init(declaration: String, size: CGFloat = 132, onSpoken: @escaping (Int) -> Void) {
        self.declaration = declaration
        self.size = size
        self.onSpoken = onSpoken
    }

    var body: some View {
        VStack(spacing: Theme.Space.m) {
            ZStack {
                // At rest, a slow gold breath behind the mic.
                MicBreathingGlow(size: size, active: !isPressing && isEnabled, reduceMotion: reduceMotion)

                // The glass ring the charge runs around.
                Color.clear
                    .frame(width: ringSize + 22, height: ringSize + 22)
                    .premiumGlass(in: Circle())

                if !reduceMotion {
                    pulseRings
                }

                // Track.
                Circle()
                    .stroke(Theme.Colors.hairlineStrong, lineWidth: 5)
                    .frame(width: ringSize, height: ringSize)

                // The charge: fills with gold at the pace of the line.
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Theme.Gradients.goldFill, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: ringSize, height: ringSize)
                    .shadow(color: Theme.Colors.gold.opacity(isPressing ? 0.7 : 0.3), radius: 8)

                // The gold core.
                ZStack {
                    Circle().fill(Theme.Gradients.goldFill)
                    // A soft sheen over the top half.
                    Circle()
                        .fill(LinearGradient(colors: [Color.white.opacity(0.32), Color.white.opacity(0)],
                                             startPoint: .top, endPoint: .center))
                        .padding(2)
                    Circle()
                        .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.6),
                                                              Color.white.opacity(0.05),
                                                              Theme.Colors.bubbleOrange.opacity(0.5)],
                                                     startPoint: .top, endPoint: .bottom),
                                      lineWidth: 1)
                }
                .frame(width: size, height: size)
                .shadow(color: Theme.Colors.goldDeep.opacity(isPressing ? 0.6 : 0.35),
                        radius: isPressing ? 26 : 16, x: 0, y: isPressing ? 4 : 8)

                Image(systemName: isFull ? "checkmark" : "mic.fill")
                    .font(.system(size: size * 0.32, weight: .semibold))
                    .foregroundColor(Theme.Colors.ink)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)

                MicBurst(trigger: burstID, reduceMotion: reduceMotion)
            }
            .frame(width: size + 80, height: size < 100 ? size + 44 : size + 80)
            .scaleEffect(isPressing && !reduceMotion ? 1.05 : 1)
            .animation(Theme.Motion.press, value: isPressing)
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
                .themeText(.callout)
                .foregroundColor(isPressing || showShortHint ? Theme.Colors.goldText : Theme.Colors.textSecondary)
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
                    .stroke(Theme.Colors.gold.opacity(ring == 0 ? 0.4 : 0.22), lineWidth: 1.5)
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
        if isFull { return String(localized: "Let go when you're done.") }
        if isPressing {
            return reachedMinimum
                ? String(localized: "Keep speaking. Take as long as you need.")
                : String(localized: "Speak it out loud\u{2026}")
        }
        if showShortHint { return String(localized: "Hold the mic while you speak it.") }
        return String(localized: "Hold the mic and speak it out loud")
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
        Haptics.selection()

        let duration = chargeDuration
        progress = 0
        withAnimation(.linear(duration: duration)) { progress = 1 }
        if !reduceMotion {
            // Flip after the press lands so the repeating animation starts.
            Task { @MainActor in pulse = true }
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
            Haptics.capture()
            burstID += 1
            withAnimation(.easeOut(duration: 0.3)) { progress = 1 }
            onSpoken(heldMs)
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 600_000_000)
                withAnimation(.easeOut(duration: 0.3)) { progress = 0 }
            }
        } else {
            // Too short to count: a quiet tick and a hint, no warning buzz.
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

/// A soft gold glow behind the mic that slowly swells and settles while it
/// waits to be pressed. Static under Reduce Motion; gone while pressed.
private struct MicBreathingGlow: View {
    let size: CGFloat
    let active: Bool
    let reduceMotion: Bool

    @State private var breathing = false

    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [Theme.Colors.bubbleGold.opacity(0.42),
                                          Theme.Colors.gold.opacity(0.14),
                                          Theme.Colors.gold.opacity(0)],
                                 center: .center,
                                 startRadius: size * 0.3,
                                 endRadius: size * 0.95))
            .frame(width: size * 1.9, height: size * 1.9)
            .scaleEffect(breathing ? 1.08 : 0.92)
            .opacity(active ? (breathing ? 1 : 0.55) : 0)
            .animation(.easeOut(duration: 0.3), value: active)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                    breathing = true
                }
            }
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
                .stroke(Theme.Colors.goldLight.opacity(0.8), lineWidth: 2)
                .frame(width: 120, height: 120)
                .scaleEffect(fired ? 1.9 : 0.9)
                .opacity(visible && !fired ? 1 : 0)

            if !reduceMotion {
                ForEach(0..<count, id: \.self) { index in
                    let angle = Double(index) / Double(count) * 2 * Double.pi
                    let reach: CGFloat = index % 3 == 0 ? radius * 0.75 : radius
                    let travel: CGFloat = fired ? reach : reach * 0.35
                    Circle()
                        .fill(index % 4 == 0 ? Theme.Colors.goldLight : Theme.Colors.bubbleGold)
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
            Task { @MainActor in
                withAnimation(.easeOut(duration: 0.8)) { fired = true }
                try? await Task.sleep(nanoseconds: 850_000_000)
                visible = false
                fired = false
            }
        }
    }
}

#Preview {
    HoldToSpeakMic(declaration: "Fear, you have no place in me. I have peace that passes understanding.") { _ in }
        .padding()
        .premiumBackground(glow: 0.4)
}
