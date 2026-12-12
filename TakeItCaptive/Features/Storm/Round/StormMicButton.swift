import SwiftUI
import CaptiveCore

/// The storm mic, in the look of `HoldToSpeakMic` (a gold core in a ring of
/// glass), but it really listens: press starts `StormListener`, release ends
/// the attempt. While held, the ring follows the live loudness, so speaking
/// up visibly charges the strike.
///
/// Driven by a zero-distance `DragGesture`, as HoldToSpeakMic is, because
/// the release is the signal. Reduce Motion drops the pulse and press scale;
/// the level ring stays (it is information).
struct StormMicButton: View {
    @ObservedObject var listener: StormListener
    let isHolding: Bool
    let isEnabled: Bool
    let onPress: () -> Void
    let onRelease: () -> Void
    /// VoiceOver's "Declare" action.
    let onDeclare: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pressing = false
    @State private var pulse = false

    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 84
    private var ringSize: CGFloat { size + 22 }

    init(listener: StormListener, isHolding: Bool, isEnabled: Bool,
         onPress: @escaping () -> Void, onRelease: @escaping () -> Void, onDeclare: @escaping () -> Void) {
        self.listener = listener
        self.isHolding = isHolding
        self.isEnabled = isEnabled
        self.onPress = onPress
        self.onRelease = onRelease
        self.onDeclare = onDeclare
    }

    var body: some View {
        ZStack {
            Color.clear
                .frame(width: ringSize + 18, height: ringSize + 18)
                .premiumGlass(in: Circle())

            if !reduceMotion {
                Circle()
                    .stroke(Theme.Colors.gold.opacity(0.4), lineWidth: 1.5)
                    .frame(width: size, height: size)
                    .scaleEffect(isHolding && pulse ? 1.6 : 1)
                    .opacity(isHolding ? (pulse ? 0 : 1) : 0)
                    .animation(isHolding
                               ? .easeOut(duration: 1).repeatForever(autoreverses: false)
                               : .easeOut(duration: 0.2),
                               value: pulse)
                    .allowsHitTesting(false)
            }

            Circle()
                .stroke(Theme.Colors.hairlineStrong, lineWidth: 5)
                .frame(width: ringSize, height: ringSize)

            // The live level: louder speech, fuller ring.
            Circle()
                .trim(from: 0, to: isHolding ? CGFloat(max(listener.level, 0.04)) : 0)
                .stroke(Theme.Gradients.goldFill, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: ringSize, height: ringSize)
                .shadow(color: Theme.Colors.gold.opacity(isHolding ? 0.7 : 0.2), radius: 8)
                .animation(.linear(duration: 0.12), value: listener.level)

            ZStack {
                Circle().fill(Theme.Gradients.goldFill)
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
            .shadow(color: Theme.Colors.goldDeep.opacity(isHolding ? 0.6 : 0.35),
                    radius: isHolding ? 24 : 14, x: 0, y: isHolding ? 4 : 7)

            Image(systemName: "mic.fill")
                .font(.system(size: size * 0.34, weight: .semibold))
                .foregroundColor(Theme.Colors.ink)
                .accessibilityHidden(true)
        }
        .frame(width: ringSize + 30, height: ringSize + 30)
        .scaleEffect(isHolding && !reduceMotion ? 1.05 : 1)
        .animation(Theme.Motion.press, value: isHolding)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !pressing else { return }
                    pressing = true
                    onPress()
                    if !reduceMotion {
                        Task { @MainActor in pulse = true }
                    }
                }
                .onEnded { _ in
                    guard pressing else { return }
                    pressing = false
                    pulse = false
                    onRelease()
                }
        )
        .allowsHitTesting(isEnabled)
        .opacity(isEnabled || isHolding ? 1 : 0.5)
        .onChange(of: isHolding) { _, holding in
            // The round can end a hold on its own (time up, the app leaving
            // the foreground); a later touch then starts fresh.
            if !holding {
                pulse = false
                pressing = false
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text("Hold to speak"))
        .accessibilityHint(Text("Hold while you speak the declaration out loud, then let go."))
        .accessibilityAction(named: Text("Declare")) {
            onDeclare()
        }
    }
}
