import SwiftUI
#if canImport(PostHog)
import PostHog
#endif

extension View {
    /// For a screen people tap through quickly on purpose, like the intro.
    /// PostHog calls 3 quick taps in one spot a `$rageclick`; this keeps taps
    /// here from being counted as frustration.
    @ViewBuilder
    func expectsFastTaps() -> some View {
        #if canImport(PostHog)
        postHogNoRageClick()
        #else
        self
        #endif
    }
}
