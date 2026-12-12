//
//  PaywallView.swift
//  TakeItCaptive
//
//  The paywall, on the inheritance paywall's layout (Opal's): a slideshow of
//  what the app does runs across the top on its own, and the plan, the
//  button and the fine print stay on screen underneath the whole time, so
//  nothing that decides the sale is ever below the fold.
//
//    Slides: "Answer every anxious thought" (their onboarding thought),
//    "It is written" (a verse and declaration), "Speak it out loud" (the
//    mic), "Watch the ground you take" (their counter). Auto-advances; a
//    swipe or a dot tap hands control to them for good.
//
//  The close button: in onboarding, the first close shows the one-time
//  $19.99 first-year offer; the second close finishes. `onFinish` runs once,
//  after a purchase, a restore, or the last close.
//

import SwiftUI
import CaptiveCore

/// Legal links on the paywall.
enum PaywallLinks {
    /// Apple's standard EULA, as SpeakLife uses.
    /// TODO(legal): swap for Take It Captive's own terms if it has any.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")
    /// TODO(legal): Take It Captive's privacy policy URL. App Review requires
    /// it on the paywall; the link is hidden until this is set.
    static let privacy: URL? = nil
}

struct PaywallView: View {
    let placement: PaywallPlacement
    let onFinish: () -> Void

    @EnvironmentObject private var env: AppEnvironment
    @StateObject private var model: PaywallViewModel
    @State private var slide = 0
    @State private var userPaged = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let slideTitles = [
        "Answer every anxious thought",
        "It is written",
        "Speak it out loud",
        "Watch the ground you take",
    ]

    init(placement: PaywallPlacement, onFinish: @escaping () -> Void) {
        self.placement = placement
        self.onFinish = onFinish
        _model = StateObject(wrappedValue: PaywallViewModel(placement: placement))
    }

    var body: some View {
        ZStack {
            ThemeBackground()
            VStack(spacing: 0) {
                topBar
                slideshow
                Spacer(minLength: 8)
                footer
            }
        }
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .sheet(isPresented: $model.showsFallback) {
            FallbackOfferView(model: model)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .alert("Take It Captive", isPresented: Binding(get: { model.alertMessage != nil },
                                                       set: { if !$0 { model.alertMessage = nil } })) {
            Button("OK", role: .cancel) { model.alertMessage = nil }
        } message: {
            Text(model.alertMessage ?? "")
        }
        .task {
            model.configure(env: env, onFinish: onFinish)
            await model.load()
        }
        // Advance the slideshow until they take it over. A task rather than a
        // Timer property, which a parent re-render would restart.
        .task {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_400_000_000)
                guard !Task.isCancelled, !userPaged, !model.showsFallback else { continue }
                withAnimation(.easeInOut(duration: 0.5)) { slide = (slide + 1) % Self.slideTitles.count }
            }
        }
    }

    // MARK: Top

    private var topBar: some View {
        ZStack {
            HStack(spacing: 8) {
                ForEach(Self.slideTitles.indices, id: \.self) { index in
                    Button {
                        userPaged = true
                        Haptics.tick()
                        withAnimation(.easeInOut(duration: 0.4)) { slide = index }
                    } label: {
                        Capsule()
                            .fill(index == slide ? Theme.Colors.gold : Color.white.opacity(0.3))
                            .frame(width: index == slide ? 18 : 7, height: 7)
                            // The dot is small; the tap target is not.
                            .frame(minWidth: 28, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Slide \(index + 1) of \(Self.slideTitles.count): \(Self.slideTitles[index])")
                    .accessibilityAddTraits(index == slide ? .isSelected : [])
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: slide)

            HStack {
                Spacer()
                Button {
                    model.close()
                } label: {
                    Image(systemName: "xmark")
                        .font(Theme.Fonts.ui(15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.45))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Close")
            }
            .padding(.trailing, 8)
        }
        .padding(.top, 8)
    }

    private var slideshow: some View {
        TabView(selection: Binding(get: { slide }, set: { newValue in
            if newValue != slide {
                userPaged = true
                Haptics.tick()
            }
            slide = newValue
        })) {
            ForEach(Self.slideTitles.indices, id: \.self) { index in
                VStack(spacing: 18) {
                    Text(Self.slideTitles[index])
                        .font(Theme.Fonts.ui(24, weight: .bold))
                        .foregroundColor(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 36)
                        .accessibilityAddTraits(.isHeader)
                    ZStack {
                        Circle()
                            .fill(RadialGradient(colors: [Theme.Colors.gold.opacity(0.22), .clear],
                                                 center: .center, startRadius: 0, endRadius: 170))
                            .frame(width: 340, height: 340)
                            .accessibilityHidden(true)
                        slideCard(index)
                            .frame(maxWidth: 300)
                            .padding(.horizontal, 24)
                    }
                    .frame(height: 250)
                }
                .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .frame(minHeight: 300, maxHeight: 360)
    }

    @ViewBuilder
    private func slideCard(_ index: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            switch index {
            case 0:
                ThemeEyebrow("THE THOUGHT")
                Text("\u{201C}\(model.thought ?? "I'm afraid something bad is going to happen.")\u{201D}")
                    .font(Theme.Fonts.ui(15, weight: .medium))
                    .strikethrough(true, color: Theme.Colors.muted)
                    .foregroundColor(Theme.Colors.muted)
                    .lineLimit(3)
                if let declaration = model.declaration {
                    Text(declaration)
                        .font(Theme.Fonts.declaration(16))
                        .foregroundStyle(Theme.Gradients.goldText)
                        .lineLimit(4)
                }
                Text("Answered in under a minute")
                    .font(Theme.Fonts.ui(13))
                    .foregroundColor(Theme.Colors.muted)
            case 1:
                ThemeEyebrow("IT IS WRITTEN")
                Text(model.verseText ?? "")
                    .font(Theme.Fonts.verse(17))
                    .foregroundColor(Theme.Colors.textPrimary)
                    .lineLimit(5)
                if let reference = model.verseReference {
                    Text(reference)
                        .font(Theme.Fonts.ui(12, weight: .semibold))
                        .foregroundColor(Theme.Colors.goldText)
                }
                if let declaration = model.declaration {
                    Text(declaration)
                        .font(Theme.Fonts.declaration(15))
                        .foregroundStyle(Theme.Gradients.goldText)
                        .lineLimit(3)
                }
            case 2:
                ThemeEyebrow("BEAT IT")
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .stroke(Theme.Colors.gold.opacity(0.25), lineWidth: 6)
                            .frame(width: 64, height: 64)
                        Image(systemName: "mic.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(Theme.Colors.ink)
                            .frame(width: 52, height: 52)
                            .background(Circle().fill(Theme.Gradients.goldFill))
                    }
                    .accessibilityHidden(true)
                    Text("Hold, and say the answer out loud.")
                        .font(Theme.Fonts.ui(15, weight: .semibold))
                        .foregroundColor(Theme.Colors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Jesus answered every thought with the Word. Out loud.")
                    .font(Theme.Fonts.ui(13))
                    .foregroundColor(Theme.Colors.muted)
                    .fixedSize(horizontal: false, vertical: true)
            default:
                ThemeEyebrow("THOUGHTS TAKEN CAPTIVE")
                RollingCounter(value: max(model.totalSpoken, 1), font: Theme.Fonts.ui(48, weight: .bold), ticks: false,
                               accessibilityUnit: "declarations spoken")
                    .foregroundStyle(Theme.Gradients.goldText)
                Text("Every one you speak counts. The counter never resets.")
                    .font(Theme.Fonts.ui(13))
                    .foregroundColor(Theme.Colors.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themeCard()
        .accessibilityElement(children: .combine)
    }

    // MARK: Footer (always on screen)

    private var footer: some View {
        VStack(spacing: 12) {
            planCard
            GoldButton(title: model.ctaTitle, isLoading: model.isPurchasing) {
                model.purchaseMain()
            }
            .disabled(model.state != .ready)
            Text(model.finePrint)
                .font(Theme.Fonts.ui(12))
                .foregroundColor(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 26) {
                if let terms = PaywallLinks.terms {
                    Link("Terms", destination: terms)
                }
                if let privacy = PaywallLinks.privacy {
                    Link("Privacy", destination: privacy)
                }
                Button("Restore") { model.restore() }
                    .disabled(model.isPurchasing)
            }
            .font(Theme.Fonts.ui(12))
            .foregroundColor(Theme.Colors.muted)
            .tint(Theme.Colors.muted)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }

    @ViewBuilder
    private var planCard: some View {
        VStack(spacing: 12) {
            switch model.state {
            case .loading:
                ProgressView()
                    .tint(.white)
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .accessibilityLabel("Loading the plan")
            case .failed:
                VStack(spacing: 8) {
                    Text("We couldn't reach the App Store.")
                        .font(Theme.Fonts.ui(15))
                        .foregroundColor(Theme.Colors.textPrimary)
                    Button("Try again") { model.retry() }
                        .font(Theme.Fonts.ui(15, weight: .semibold))
                        .foregroundColor(Theme.Colors.goldText)
                }
                .frame(maxWidth: .infinity, minHeight: 80)
            case .ready:
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Yearly")
                            .font(Theme.Fonts.ui(17, weight: .semibold))
                            .foregroundColor(Theme.Colors.textPrimary)
                        Text("One plan. Everything included.")
                            .font(Theme.Fonts.ui(13))
                            .foregroundColor(Theme.Colors.muted)
                    }
                    Spacer()
                    Text(model.priceText)
                        .font(Theme.Fonts.ui(17, weight: .semibold))
                        .foregroundColor(Theme.Colors.textPrimary)
                }
                .padding(.horizontal, 4)
                .accessibilityElement(children: .combine)
                if let trialLine = model.trialLine {
                    HStack {
                        Text(trialLine)
                            .font(Theme.Fonts.ui(15, weight: .semibold))
                            .foregroundColor(Theme.Colors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.heavy))
                            .foregroundColor(Theme.Colors.ink)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Theme.Colors.gold))
                            .accessibilityHidden(true)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.Colors.nightDeep.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Theme.Colors.gold.opacity(0.35), lineWidth: 1))
                    Label("We'll remind you before your trial ends.", systemImage: "bell.fill")
                        .font(Theme.Fonts.ui(13))
                        .foregroundColor(Theme.Colors.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }
            }
        }
        .padding(16)
        .themeCard(cornerRadius: 26)
    }
}
