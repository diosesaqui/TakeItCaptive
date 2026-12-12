//
//  FallbackOfferView.swift
//  TakeItCaptive
//
//  The one-time offer shown the first time the onboarding paywall is closed
//  (SpeakLife's dismissed-paywall gift, here $19.99 for the first year, then
//  $29.99/year). Shown once ever. "No thanks" is the second close and ends
//  onboarding; a swipe down returns to the paywall.
//

import SwiftUI
import CaptiveCore

struct FallbackOfferView: View {
    @ObservedObject var model: PaywallViewModel

    /// The sheet opens exactly as tall as its content, so both buttons show.
    @State private var contentHeight: CGFloat = 0

    private var offer: PlanOffer? { model.fallbackOffer }

    /// "$19.99 for your first year"
    private var introLine: String {
        offer?.introDescription ?? String(localized: "A lower price for your first year")
    }

    /// "Then $29.99/year. Cancel anytime."
    private var renewalLine: String {
        guard let offer else { return String(localized: "Cancel anytime.") }
        return String(localized: "Then \(offer.displayPrice)/year. Cancel anytime.")
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: Theme.Space.l) {
                VStack(spacing: Theme.Space.m) {
                    CaptiveMark(revealed: true, glow: true, haptic: false)
                        .frame(width: 76, height: 76)
                    VStack(spacing: Theme.Space.xs) {
                        ThemeEyebrow(String(localized: "ONE TIME ONLY"))
                        Text("Before you go")
                            .themeText(.title)
                            .foregroundColor(Theme.Colors.textPrimary)
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                .padding(.top, Theme.Space.xl)

                offerCard

                VStack(spacing: Theme.Space.xs) {
                    GoldButton(title: String(localized: "Claim my first year"), isLoading: model.isPurchasing) {
                        model.purchaseFallback()
                    }
                    .disabled(offer == nil)
                    QuietButton(title: String(localized: "No thanks"), style: .plain) {
                        model.declineFallback()
                    }
                    .disabled(model.isPurchasing)
                }
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.bottom, Theme.Space.s)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(contentHeight > 0 ? [.height(contentHeight)] : [.medium])
        .premiumBackground(glow: 1)
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        // The paywall's own alert can't show over this sheet.
        .alert("Take It Captive", isPresented: Binding(get: { model.alertMessage != nil },
                                                       set: { if !$0 { model.alertMessage = nil } })) {
            Button("OK", role: .cancel) { model.alertMessage = nil }
        } message: {
            Text(model.alertMessage ?? "")
        }
    }

    /// The offer itself: a glass card with a gold hairline, like the
    /// paywall's plan card.
    private var offerCard: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
        return VStack(spacing: Theme.Space.s) {
            Text(introLine)
                .themeText(.declaration)
                .foregroundStyle(Theme.Gradients.goldText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(renewalLine)
                .themeText(.caption)
                .foregroundColor(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Rectangle()
                .fill(Theme.Colors.hairline)
                .frame(height: 1)
                .padding(.vertical, Theme.Space.xxs)
                .accessibilityHidden(true)
            Text("Keep answering every anxious thought with the Word, all year.")
                .themeText(.body)
                .foregroundColor(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Space.card)
        .frame(maxWidth: .infinity)
        .premiumGlass(cornerRadius: Theme.Radius.large, tint: Theme.Colors.gold.opacity(0.07))
        .overlay {
            shape.strokeBorder(Theme.Gradients.goldText, lineWidth: 1)
                .opacity(0.75)
                .allowsHitTesting(false)
        }
        .background {
            GoldHalo(shape: shape, strength: 0.22)
        }
    }
}
