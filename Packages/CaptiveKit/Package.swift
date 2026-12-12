// swift-tools-version:5.10
import PackageDescription

// CaptiveCore holds every piece of Take It Captive's logic that has no UI and
// no Apple-only framework: models, service protocols, safety screening, the
// answer fallback chain, the free allowance, reminder planning and the bridge
// and review policies. It imports Foundation only, so it can be tested on any
// machine and shared later with SpeakLife.
let package = Package(
    name: "CaptiveKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "CaptiveCore", targets: ["CaptiveCore"]),
    ],
    targets: [
        .target(name: "CaptiveCore"),
        .testTarget(
            name: "CaptiveCoreTests",
            dependencies: ["CaptiveCore"],
            resources: [.copy("Resources")]
        ),
    ]
)
