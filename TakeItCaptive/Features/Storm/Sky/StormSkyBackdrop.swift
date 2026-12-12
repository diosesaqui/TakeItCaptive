import SwiftUI
import CaptiveCore

// MARK: - Backdrop

/// The sky for one storm stage, filling whatever frame it is given:
/// the stage's looping video (muted, aspect fill), or its still when there is
/// no video, or a drawn gradient when neither asset is in the bundle yet.
/// Reduce Motion shows the still (or the gradient), never the video.
///
/// A stage change crossfades. `isPlaying` false pauses the video (off
/// screen, app inactive, something covering it).
///
/// Decorative: hidden from VoiceOver. Callers that make the sky tappable
/// give it their own accessible control (Home's sky capsule).
struct StormSkyBackdrop: View {
    let stage: StormStage
    var isPlaying: Bool = true

    init(stage: StormStage, isPlaying: Bool = true) {
        self.stage = stage
        self.isPlaying = isPlaying
    }

    var body: some View {
        ZStack {
            SkyBackdropStageView(stage: stage, isPlaying: isPlaying)
                .id(stage)
                .transition(.opacity)
        }
        .animation(.easeInOut(duration: 1.2), value: stage)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// One stage's layers, back to front: gradient, still, video. Each layer
/// covers the one under it once it has something to show, so a missing or
/// still-loading asset never leaves a hole.
private struct SkyBackdropStageView: View {
    let stage: StormStage
    let isPlaying: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Color.clear
            .overlay {
                SkyBackdropGradient(stage: stage)
            }
            .overlay {
                if let still = StormAssets.still(for: stage) {
                    Image(uiImage: still)
                        .resizable()
                        .scaledToFill()
                }
            }
            .overlay {
                if !reduceMotion, let url = StormAssets.videoURL(for: stage) {
                    SkyLoopPlayerView(url: url, isPlaying: isPlaying)
                }
            }
            .clipped()
    }
}

// MARK: - Drawn sky

/// The drawn stand-in for a stage, used until the loops and stills are
/// bundled: raging near-black slate, building grey-blue, gathering soft
/// grey, breaking warm gold under a dusk-blue top.
struct SkyBackdropGradient: View {
    let stage: StormStage

    init(stage: StormStage) {
        self.stage = stage
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: Self.colors(for: stage), startPoint: .top, endPoint: .bottom)
            if stage == .breaking {
                // The sun breaking through near the horizon.
                RadialGradient(colors: [Theme.Colors.goldLight.opacity(0.6),
                                        Theme.Colors.gold.opacity(0.22),
                                        Theme.Colors.gold.opacity(0)],
                               center: UnitPoint(x: 0.5, y: 0.8),
                               startRadius: 0,
                               endRadius: 340)
            }
        }
    }

    /// Top of the sky to the horizon.
    static func colors(for stage: StormStage) -> [Color] {
        switch stage {
        case .raging:
            return [Theme.rgb(0x05070C), Theme.rgb(0x121823), Theme.rgb(0x232B37)]
        case .building:
            return [Theme.rgb(0x262F3D), Theme.rgb(0x3F4D61), Theme.rgb(0x5A6A7E)]
        case .gathering:
            return [Theme.rgb(0x4E5763), Theme.rgb(0x707986), Theme.rgb(0x939BA6)]
        case .breaking:
            return [Theme.rgb(0x26336A), Theme.rgb(0x8C6A5A), Theme.rgb(0xE8A657), Theme.rgb(0xF8D58C)]
        }
    }
}

// MARK: - Home

/// Home's sky: the backdrop across the top of the screen (from the very top
/// edge, under the status bar), darkened by a scrim so the counter, the top
/// bar and the prompt stay readable, and fading into the navy canvas below.
///
/// Put it in Home's background. The visible sky is one tap target
/// (`onTap`); everything drawn over it keeps its own taps.
struct HomeSkyLayer: View {
    let stage: StormStage
    let isPlaying: Bool
    /// Share of the screen's height the sky covers, measured from the top.
    var heightFraction: CGFloat = 0.5
    var onTap: (() -> Void)?

    init(stage: StormStage, isPlaying: Bool, heightFraction: CGFloat = 0.5, onTap: (() -> Void)? = nil) {
        self.stage = stage
        self.isPlaying = isPlaying
        self.heightFraction = heightFraction
        self.onTap = onTap
    }

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height * heightFraction
            StormSkyBackdrop(stage: stage, isPlaying: isPlaying)
                .frame(width: geo.size.width, height: height)
                .overlay { scrim }
                .mask { fade }
                .contentShape(Rectangle())
                .onTapGesture { onTap?() }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
        }
        // The whole screen, keyboard included, so the sky never jumps when
        // the field is focused.
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// Dark at the very top (status bar, glass buttons), lighter where the
    /// counter sits, then navy toward the prompt.
    private var scrim: some View {
        let extra: Double = stage == .breaking ? 0.1 : 0
        return LinearGradient(stops: [
            Gradient.Stop(color: Color.black.opacity(0.45 + extra), location: 0),
            Gradient.Stop(color: Color.black.opacity(0.22 + extra), location: 0.3),
            Gradient.Stop(color: Theme.Colors.night.opacity(0.55), location: 0.72),
            Gradient.Stop(color: Theme.Colors.night.opacity(0.9), location: 1),
        ], startPoint: .top, endPoint: .bottom)
    }

    /// Fades the sky out into the canvas, so there is no edge.
    private var fade: some View {
        LinearGradient(stops: [
            Gradient.Stop(color: .black, location: 0),
            Gradient.Stop(color: .black, location: 0.5),
            Gradient.Stop(color: .black.opacity(0), location: 1),
        ], startPoint: .top, endPoint: .bottom)
    }
}

// MARK: - Sky capsule

/// The one clear, accessible way into a storm round from Home: a small glass
/// capsule naming the sky ("Clear for 14 hours", "Storm building") with a
/// chevron.
struct StormSkyCapsule: View {
    let state: SkyState
    let clearHoursLeft: Int?
    let action: () -> Void

    init(state: SkyState, clearHoursLeft: Int?, action: @escaping () -> Void) {
        self.state = state
        self.clearHoursLeft = clearHoursLeft
        self.action = action
    }

    private var isGolden: Bool {
        switch state {
        case .clear, .firstStorm: return true
        case .gathering, .building, .raging: return false
        }
    }

    var body: some View {
        let line = StormSkyCopy.line(for: state, clearHoursLeft: clearHoursLeft)
        Button(action: action) {
            HStack(spacing: Theme.Space.xs) {
                Image(systemName: StormSkyCopy.symbol(for: state))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(isGolden ? Theme.Colors.goldText : Theme.Colors.cloudLight)
                    .accessibilityHidden(true)
                Text(line)
                    .font(Theme.Fonts.ui(14, weight: .medium))
                    .foregroundColor(Theme.Colors.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Theme.Colors.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Space.m)
            .padding(.vertical, 9)
            .premiumGlass(in: Capsule(), interactive: true)
            // A full 44 pt target around the slimmer capsule.
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(GoldPressStyle(scale: 0.95, haptic: .selection))
        .accessibilityLabel(Text(line))
        .accessibilityHint(Text("Starts a storm round. Speak your declarations to break it."))
        .animation(Theme.Motion.select, value: line)
    }
}
