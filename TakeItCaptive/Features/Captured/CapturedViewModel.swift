import Foundation
import Combine
import CaptiveCore

/// Captured: decides what follows the moment (bridge card, rating prompt).
@MainActor
final class CapturedViewModel: ObservableObject {

    let result: SpokenResult

    private let analytics: AnalyticsTracking

    /// Apple's guidance and the spec: never ask for a rating in the same
    /// session as the SpeakLife card. Lives for the app process.
    private static var bridgeShownThisSession = false
    private var reviewHandled = false

    init(result: SpokenResult, analytics: AnalyticsTracking) {
        self.result = result
        self.analytics = analytics
    }

    /// The count before this speaking, where the counter starts rolling from.
    var startingTotal: Int { max(result.totalSpoken - 1, 0) }

    var bridgePlacement: BridgePlacement? {
        guard result.showBridgeCard else { return nil }
        return result.captureNumber == 3 ? .thirdCapture : .tenthCapture
    }

    func bridgeCardShown() {
        Self.bridgeShownThisSession = true
    }

    /// The placement to request a rating for, once, or nil. The service
    /// decides when one is due (`requestReview`); this only applies the
    /// screen-level rules.
    /// TODO(review): also skip right after a closed paywall or failed purchase
    /// (needs a signal from the subscription service).
    func takeReviewPlacement() -> ReviewPlacement? {
        guard !reviewHandled else { return nil }
        reviewHandled = true
        guard let placement = result.requestReview,
              !result.showBridgeCard,
              !Self.bridgeShownThisSession else { return nil }
        analytics.track(.reviewPromptRequested(placement: placement))
        return placement
    }
}
