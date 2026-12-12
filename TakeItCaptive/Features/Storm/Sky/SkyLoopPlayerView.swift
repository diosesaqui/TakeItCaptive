import SwiftUI
import UIKit
import AVFoundation

/// A muted, endlessly looping video drawn edge to edge (aspect fill), for the
/// sky behind Home. `AVQueuePlayer` + `AVPlayerLooper` on an `AVPlayerLayer`
/// backed view, so the loop is gapless and costs no SwiftUI redraws.
///
/// `isPlaying` false pauses it on its current frame (off screen, app
/// inactive, a cover on top). The video is muted; export the stage loops
/// without an audio track so Home never touches the audio session.
struct SkyLoopPlayerView: UIViewRepresentable {
    let url: URL
    var isPlaying: Bool = true

    func makeUIView(context: Context) -> SkyLoopPlayerUIView {
        SkyLoopPlayerUIView()
    }

    func updateUIView(_ view: SkyLoopPlayerUIView, context: Context) {
        view.load(url)
        view.setPlaying(isPlaying)
    }

    static func dismantleUIView(_ view: SkyLoopPlayerUIView, coordinator: ()) {
        view.tearDown()
    }
}

final class SkyLoopPlayerUIView: UIView {

    override class var layerClass: AnyClass { AVPlayerLayer.self }

    private var playerLayer: AVPlayerLayer {
        // layerClass above makes this always an AVPlayerLayer.
        layer as! AVPlayerLayer
    }

    private let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private var loadedURL: URL?
    private var wantsPlaying = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    private func configure() {
        backgroundColor = .clear
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        // The loops are decorative: never let them start AirPlay or show in
        // the Now Playing controls.
        player.allowsExternalPlayback = false
        playerLayer.videoGravity = .resizeAspectFill
        playerLayer.player = player
    }

    /// Loads `url` once; a new URL replaces the loop.
    func load(_ url: URL) {
        guard url != loadedURL else { return }
        loadedURL = url
        looper?.disableLooping()
        player.pause()
        player.removeAllItems()
        let item = AVPlayerItem(url: url)
        looper = AVPlayerLooper(player: player, templateItem: item)
        if wantsPlaying {
            player.play()
        }
    }

    func setPlaying(_ playing: Bool) {
        wantsPlaying = playing
        if playing {
            if player.timeControlStatus != .playing {
                player.play()
            }
        } else {
            player.pause()
        }
    }

    func tearDown() {
        wantsPlaying = false
        player.pause()
        looper?.disableLooping()
        looper = nil
        player.removeAllItems()
        playerLayer.player = nil
        loadedURL = nil
    }
}
