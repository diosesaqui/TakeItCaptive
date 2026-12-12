import Foundation

/// When the SpeakLife bridge card shows on the Captured screen: after the 3rd
/// and the 10th post-onboarding capture. The Settings row is permanent and not
/// governed here.
public enum BridgePolicy {

    public static let captureNumbers: Set<Int> = [3, 10]

    public static func shouldShowBridge(afterCaptureNumber captureNumber: Int) -> Bool {
        captureNumbers.contains(captureNumber)
    }

    /// The analytics placement for a card shown after this capture, if any.
    public static func placement(afterCaptureNumber captureNumber: Int) -> BridgePlacement? {
        switch captureNumber {
        case 3: return .thirdCapture
        case 10: return .tenthCapture
        default: return nil
        }
    }
}
