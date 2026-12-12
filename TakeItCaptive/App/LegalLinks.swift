import Foundation

/// The one place the legal addresses live. The paywall and Settings both
/// read these, and they must match the App Store Connect fields
/// (Privacy Policy URL, and the EULA).
enum LegalLinks {
    /// Take It Captive's privacy policy. A public claude.ai page for now;
    /// swap this one line for a speaklife.app page when there is one, and
    /// update App Store Connect to match.
    static let privacy = URL(string: "https://claude.ai/artifact/NGUBp9wBYiTTuQqQ5ftbGj")!

    /// Apple's standard EULA (Terms of Use), as SpeakLife uses.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
}
