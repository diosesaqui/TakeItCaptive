import Foundation
import UIKit
import CaptiveCore

/// Where the storm-stage loops and stills live in the bundle.
///
/// Drop the four processed HEVC loops (1080x1920, seamless, one grade) into
/// `TakeItCaptive/Resources/Storm/` with exactly these names:
///   storm_stage1_gathering.mov
///   storm_stage2_building.mov
///   storm_stage3_raging.mov
///   storm_stage4_breaking.mov
/// (`.mp4` also works.) The folder is synced into the app target, so adding
/// the files is all it takes. Until they are there, every storm view draws a
/// matching gradient sky instead, so the app runs without them.
/// Stills for the widget and Home: see docs/STORM_ASSETS.md.
enum StormAssets {

    static let videoExtensions = ["mov", "mp4", "m4v"]

    static func videoURL(for stage: StormStage, bundle: Bundle = .main) -> URL? {
        for ext in videoExtensions {
            if let url = bundle.url(forResource: stage.videoName, withExtension: ext)
                ?? bundle.url(forResource: stage.videoName, withExtension: ext, subdirectory: "Storm") {
                return url
            }
        }
        return nil
    }

    static var hasVideo: Bool { StormStage.allCases.allSatisfy { videoURL(for: $0) != nil } }

    /// The still for a stage from the asset catalog ("sky_storm_stage1_gathering"),
    /// or nil until it is added.
    static func still(for stage: StormStage) -> UIImage? {
        UIImage(named: stage.stillName)
    }
}
