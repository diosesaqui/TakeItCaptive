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

    private var offer: PlanOffer? { model.fallbackOffer }

    /// "$19.99 for your first year"
    private var introLine: String {
        offer?.introDescription ?? "A lower price for your first year"
    }

    /// "Then $29.99/year. Cancel anytime."
    private var renewalLine: String {
        guard let offer else { return "Cancel anytime." }
        return "Then \(offer.displayPrice)/year. Cancel anytime."
    }

    var body: some View {
        ZStack {
            Theme.Colors.night.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    CaptiveLinkMark(locked: true)
                        .frame(width: 72, height: 72)
                        .padding(.top, 28)
                    ThemeEyebrow("ONE TIME ONLY")
                    Text("Before you go")
                        .font(Theme.Fonts.ui(26, weight: .bold))
                        .foregroundColor(Theme.Colors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(introLine)
                        .font(Theme.Fonts.ui(22, weight: .semibold))
                        .foregroundStyle(Theme.Gradients.goldText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Keep answering every anxious thought with the Word, all year.")
                        .font(Theme.Fonts.ui(15))
                        .foregroundColor(Theme.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    GoldButton(title: "Claim my first year", isLoading: model.isPurchasing) {
                        model.purchaseFallback()
                    }
                    .disabled(offer == nil)
                    .padding(.top, 6)
                    Text(renewalLine)
                        .font(Theme.Fonts.ui(12))
                        .foregroundColor(Theme.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                    QuietButton(title: "No thanks") {
                        model.declineFallback()
                    }
                    .disabled(model.isPurchasing)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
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
}
