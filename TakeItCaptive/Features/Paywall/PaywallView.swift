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
    @State private var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static var slideTitles: [String] {
        [
            String(localized: "Answer every anxious thought"),
            String(localized: "It is written"),
            String(localized: "Speak it out loud"),
            String(localized: "Watch the ground you take"),
        ]
    }

    init(placement: PaywallPlacement, onFinish: @escaping () -> Void) {
        self.placement = placement
        self.onFinish = onFinish
        _model = StateObject(wrappedValue: PaywallViewModel(placement: placement))
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            slideshow
            Spacer(minLength: Theme.Space.xs)
            footer
        }
        // `minHeight: 0` keeps this the screen's height even if the content
        // runs over, so the small-iPhone check below reads the real size.
        .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .readsCompactHeight($compact)
        .premiumBackground(glow: 1)
        .environment(\.colorScheme, .dark)
        // The page can't scroll. The smallest iPhones have no room for larger
        // text without cutting the verse or the links under the button.
        .dynamicTypeSize(...(compact ? DynamicTypeSize.large : .accessibility1))
        .sheet(isPresented: $model.showsFallback) {
            FallbackOfferView(model: model)
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(Theme.Radius.xLarge)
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
                withAnimation(.easeInOut(duration: 0.6)) { slide = (slide + 1) % Self.slideTitles.count }
            }
        }
    }

    // MARK: Top

    /// The mark on the left, the page dots in the middle, the close button on
    /// the right.
    private var topBar: some View {
        ZStack {
            pageDots

            HStack {
                CaptiveMark(revealed: true, glow: false, haptic: false)
                    .frame(width: 30, height: 30)
                    .frame(width: Theme.Space.tapTarget, height: Theme.Space.tapTarget)
                Spacer()
                closeButton
            }
            .padding(.horizontal, Theme.Space.xs)
        }
        .padding(.top, Theme.Space.xs)
    }

    private var pageDots: some View {
        HStack(spacing: Theme.Space.xxs) {
            ForEach(Self.slideTitles.indices, id: \.self) { index in
                let isCurrent = index == slide
                Button {
                    guard index != slide else { return }
                    userPaged = true
                    Haptics.selection()
                    withAnimation(.easeInOut(duration: 0.45)) { slide = index }
                } label: {
                    Capsule()
                        .fill(isCurrent
                              ? AnyShapeStyle(Theme.Gradients.goldFill)
                              : AnyShapeStyle(Theme.Colors.muted.opacity(0.45)))
                        .frame(width: isCurrent ? 22 : 6, height: 6)
                        .shadow(color: Theme.Colors.goldDeep.opacity(isCurrent ? 0.5 : 0), radius: 6)
                        // The dot is small; the tap target is not.
                        .frame(minWidth: 28, minHeight: Theme.Space.tapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Slide \(index + 1) of \(Self.slideTitles.count): \(Self.slideTitles[index])")
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
        }
        .animation(Theme.Motion.select, value: slide)
    }

    /// A small glass circle.
    private var closeButton: some View {
        Button {
            model.close()
        } label: {
            Image(systemName: "xmark")
                .font(Theme.Fonts.ui(13, weight: .semibold))
                .foregroundColor(Theme.Colors.textSecondary)
                .frame(width: 32, height: 32)
                .premiumGlass(in: Circle(), interactive: true)
                .frame(width: Theme.Space.tapTarget, height: Theme.Space.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(GoldPressStyle(scale: 0.92, haptic: .selection))
        .accessibilityLabel("Close")
    }

    // MARK: Slideshow

    private var slideshow: some View {
        TabView(selection: Binding(get: { slide }, set: { newValue in
            if newValue != slide {
                userPaged = true
                Haptics.selection()
            }
            slide = newValue
        })) {
            ForEach(Self.slideTitles.indices, id: \.self) { index in
                VStack(spacing: Theme.Space.l) {
                    Text(Self.slideTitles[index])
                        .themeText(.title)
                        .foregroundColor(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Theme.Space.xl)
                        .accessibilityAddTraits(.isHeader)
                    slideCard(index)
                        .frame(maxWidth: 340)
                        .padding(.horizontal, Theme.Space.screen)
                        .background {
                            // A warm pool of light behind the card.
                            Circle()
                                .fill(RadialGradient(colors: [Theme.Colors.gold.opacity(0.18), .clear],
                                                     center: .center, startRadius: 0, endRadius: 180))
                                .frame(width: 360, height: 360)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                }
                .frame(maxHeight: .infinity)
                .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .frame(minHeight: 300, maxHeight: 380)
        // The slides can't scroll, and a verse is never cut short.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    @ViewBuilder
    private func slideCard(_ index: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            switch index {
            case 0:
                ThemeEyebrow(String(localized: "THE THOUGHT"))
                Text(OnboardingWildernessScreen.quoted(model.thought ?? Topic.anxiety.exampleThought))
                    .strikethrough(true, color: Theme.Colors.muted)
                    .themeText(.bodyEmphasis)
                    .foregroundColor(Theme.Colors.muted)
                    .lineLimit(3)
                if let declaration = model.declaration {
                    Text(declaration)
                        .themeText(.headline)
                        .foregroundStyle(Theme.Gradients.goldText)
                        .lineLimit(4)
                        .minimumScaleFactor(0.85)
                }
                Text("Answered in under a minute")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.textSecondary)
            case 1:
                ThemeEyebrow(String(localized: "IT IS WRITTEN"))
                Text(model.verseText ?? "")
                    .themeText(.verse)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .minimumScaleFactor(0.7)
                if let reference = model.verseReference {
                    Text(reference)
                        .themeText(.caption)
                        .foregroundColor(Theme.Colors.goldText)
                }
                if let declaration = model.declaration {
                    Text(declaration)
                        .themeText(.bodyEmphasis)
                        .foregroundStyle(Theme.Gradients.goldText)
                        .minimumScaleFactor(0.7)
                }
            case 2:
                ThemeEyebrow(String(localized: "BEAT IT"))
                HStack(spacing: Theme.Space.m) {
                    ZStack {
                        Circle()
                            .strokeBorder(Theme.Colors.gold.opacity(0.28), lineWidth: 5)
                            .frame(width: 64, height: 64)
                        Image(systemName: "mic.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(Theme.Colors.ink)
                            .frame(width: 50, height: 50)
                            .background(Circle().fill(Theme.Gradients.goldFill))
                            .shadow(color: Theme.Colors.goldDeep.opacity(0.45), radius: 12, y: 4)
                    }
                    .accessibilityHidden(true)
                    Text("Hold, and say the answer out loud.")
                        .themeText(.bodyEmphasis)
                        .foregroundColor(Theme.Colors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Jesus answered every thought with the Word. Out loud.")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            default:
                ThemeEyebrow(String(localized: "THOUGHTS TAKEN CAPTIVE"))
                RollingCounter(value: max(model.totalSpoken, 1), font: ThemeTextStyle.counter.font, ticks: false,
                               accessibilityText: String(localized: "\(max(model.totalSpoken, 1)) declarations spoken"))
                    .foregroundStyle(Theme.Gradients.goldText)
                Text("Every one you speak counts. The counter never resets.")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Space.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .premiumGlass(cornerRadius: Theme.Radius.large)
        .accessibilityElement(children: .combine)
    }

    // MARK: Footer (always on screen)

    private var footer: some View {
        VStack(spacing: Theme.Space.s) {
            planCard
                .padding(.bottom, Theme.Space.xxs)
            GoldButton(title: model.ctaTitle, isLoading: model.isPurchasing) {
                model.purchaseMain()
            }
            .disabled(model.state != .ready)
            Text(model.finePrint)
                .themeText(.caption)
                .foregroundColor(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Theme.Space.xs)
            legalLinks
        }
        .padding(.horizontal, Theme.Space.screen)
        .padding(.bottom, Theme.Space.xs)
    }

    /// Terms, Privacy and Restore, each with a full 44 pt target.
    private var legalLinks: some View {
        HStack(spacing: 0) {
            if let terms = PaywallLinks.terms {
                Link(destination: terms) {
                    legalLabel(String(localized: "Terms"))
                }
                .accessibilityHint("Opens in Safari.")
                legalSeparator
            }
            if let privacy = PaywallLinks.privacy {
                Link(destination: privacy) {
                    legalLabel(String(localized: "Privacy"))
                }
                .accessibilityHint("Opens in Safari.")
                legalSeparator
            }
            Button {
                model.restore()
            } label: {
                legalLabel(String(localized: "Restore"))
            }
            .buttonStyle(GoldPressStyle(scale: 0.96, haptic: .selection))
            .disabled(model.isPurchasing)
            .accessibilityLabel("Restore purchases")
        }
        .frame(maxWidth: .infinity)
    }

    private func legalLabel(_ title: String) -> some View {
        Text(title)
            .themeText(.caption)
            .foregroundColor(Theme.Colors.muted)
            .padding(.horizontal, Theme.Space.s)
            .frame(minWidth: Theme.Space.tapTarget, minHeight: Theme.Space.tapTarget)
            .contentShape(Rectangle())
    }

    private var legalSeparator: some View {
        Circle()
            .fill(Theme.Colors.muted.opacity(0.5))
            .frame(width: 3, height: 3)
            .accessibilityHidden(true)
    }

    // MARK: Plan

    private var planShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
    }

    @ViewBuilder
    private var planCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            switch model.state {
            case .loading:
                ProgressView()
                    .tint(Theme.Colors.gold)
                    .frame(maxWidth: .infinity, minHeight: 72)
                    .accessibilityLabel("Loading the plan")
            case .failed:
                VStack(spacing: Theme.Space.xxs) {
                    Text("We couldn't reach the App Store.")
                        .themeText(.body)
                        .foregroundColor(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                    Button {
                        model.retry()
                    } label: {
                        Text("Try again")
                            .themeText(.callout)
                            .foregroundColor(Theme.Colors.goldText)
                            .padding(.horizontal, Theme.Space.m)
                            .frame(minHeight: Theme.Space.tapTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(GoldPressStyle(scale: 0.96, haptic: .selection))
                }
                .frame(maxWidth: .infinity, minHeight: 72)
            case .ready:
                planRow
                if let trialLine = model.trialLine {
                    Rectangle()
                        .fill(Theme.Colors.hairline)
                        .frame(height: 1)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        HStack(alignment: .center, spacing: Theme.Space.s) {
                            Image(systemName: "gift.fill")
                                .font(Theme.Fonts.ui(14, weight: .semibold))
                                .foregroundColor(Theme.Colors.goldText)
                                .frame(width: 24)
                                .accessibilityHidden(true)
                            Text(trialLine)
                                .themeText(.bodyEmphasis)
                                .foregroundColor(Theme.Colors.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        HStack(alignment: .center, spacing: Theme.Space.s) {
                            Image(systemName: "bell.fill")
                                .font(Theme.Fonts.ui(13, weight: .semibold))
                                .foregroundColor(Theme.Colors.muted)
                                .frame(width: 24)
                                .accessibilityHidden(true)
                            Text("We'll remind you before your trial ends.")
                                .themeText(.caption)
                                .foregroundColor(Theme.Colors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .padding(Theme.Space.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .premiumGlass(cornerRadius: Theme.Radius.large,
                      tint: model.state == .ready ? Theme.Colors.gold.opacity(0.07) : nil)
        .overlay {
            // The gold hairline: this is the plan they're choosing.
            planShape
                .strokeBorder(Theme.Gradients.goldText, lineWidth: 1)
                .opacity(model.state == .ready ? 0.75 : 0)
                .allowsHitTesting(false)
        }
        .background {
            GoldHalo(shape: planShape, strength: model.state == .ready ? 0.22 : 0)
        }
        .overlay(alignment: .top) {
            // The guide sits outside the condition; inside it the overlay
            // ignores it and the tag drops onto the plan's name.
            VStack(spacing: 0) {
                if model.state == .ready { planTag }
            }
            .alignmentGuide(VerticalAlignment.top) { $0.height / 2 }
        }
        .animation(.easeOut(duration: 0.3), value: model.state)
    }

    /// An honest label on the card's top edge: what the plan is, not a
    /// discount.
    private var planTag: some View {
        Text("Everything included")
            .themeText(.eyebrow)
            .foregroundColor(Theme.Colors.ink)
            .lineLimit(1)
            .padding(.horizontal, Theme.Space.s)
            .padding(.vertical, Theme.Space.xxs)
            .background(Capsule().fill(Theme.Gradients.goldFill))
            .shadow(color: Theme.Colors.goldDeep.opacity(0.35), radius: 8, y: 2)
            .accessibilityHidden(true)
    }

    private var planRow: some View {
        HStack(alignment: .center, spacing: Theme.Space.s) {
            // The one plan, shown as chosen.
            Image(systemName: "checkmark")
                .font(Theme.Fonts.ui(12, weight: .bold))
                .foregroundColor(Theme.Colors.ink)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Theme.Gradients.goldFill))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Yearly")
                    .themeText(.headline)
                    .foregroundColor(Theme.Colors.textPrimary)
                Text("One plan. Everything included.")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Space.xs)
            VStack(alignment: .trailing, spacing: 2) {
                Text(model.priceText)
                    .themeText(.headline)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("per year")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.muted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isSelected)
    }
}
