import SpriteKit
import AVFoundation
import UIKit
import CaptiveCore

/// One storm stage as a full-screen layer: its video loop when it is bundled,
/// otherwise a matching drawn sky (a gradient with two slowly drifting cloud
/// blobs), so the round works before the videos are added.
///
/// Video: an `AVQueuePlayer` looped seamlessly by `AVPlayerLooper`, muted,
/// shown by an `SKVideoNode`, aspect filled. Call `tearDown()` before
/// dropping a layer so its player stops decoding.
final class StormStageLayer: SKNode {

    let stage: StormStage

    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private var videoNode: SKVideoNode?
    private let skySprite: SKSpriteNode?
    private var clouds: [SKSpriteNode] = []
    private let drifts: Bool
    private var layoutSize: CGSize = .zero

    /// The locked loops are vertical 9:16 (1080x1920).
    private static let videoAspect: CGFloat = 9.0 / 16.0

    init(stage: StormStage, textures: StormTextures, reduceMotion: Bool) {
        self.stage = stage
        self.drifts = !reduceMotion
        if let url = StormAssets.videoURL(for: stage) {
            let queue = AVQueuePlayer()
            queue.isMuted = true
            queue.actionAtItemEnd = .advance
            let item = AVPlayerItem(url: url)
            self.looper = AVPlayerLooper(player: queue, templateItem: item)
            self.player = queue
            self.videoNode = SKVideoNode(avPlayer: queue)
            self.skySprite = nil
        } else {
            self.skySprite = SKSpriteNode(texture: textures.sky(for: stage))
        }
        super.init()

        if let videoNode {
            addChild(videoNode)
        } else if let skySprite {
            addChild(skySprite)
            let tint = StormTextures.cloudTint(stage)
            let alphas: [CGFloat] = stage == .breaking ? [0.35, 0.25] : [0.5, 0.38]
            for alpha in alphas {
                let cloud = SKSpriteNode(texture: textures.softDot)
                cloud.color = tint
                cloud.colorBlendFactor = 1
                cloud.alpha = alpha
                cloud.blendMode = .alpha
                addChild(cloud)
                clouds.append(cloud)
            }
        }
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    /// Fills `size`, centered on (size / 2), in the parent's coordinates.
    func layout(size: CGSize) {
        guard size.width > 0, size.height > 0, size != layoutSize else { return }
        layoutSize = size
        let center = CGPoint(x: size.width / 2, y: size.height / 2)

        if let videoNode {
            var width = size.width
            var height = width / Self.videoAspect
            if height < size.height {
                height = size.height
                width = height * Self.videoAspect
            }
            videoNode.size = CGSize(width: width, height: height)
            videoNode.position = center
        }

        if let skySprite {
            skySprite.size = size
            skySprite.position = center
            for (index, cloud) in clouds.enumerated() {
                cloud.removeAction(forKey: "drift")
                let high = index == 0
                cloud.size = CGSize(width: size.width * (high ? 1.7 : 1.4), height: size.width * (high ? 0.8 : 0.6))
                cloud.position = CGPoint(x: size.width * (high ? 0.35 : 0.7),
                                         y: size.height * (high ? 0.82 : 0.6))
                guard drifts else { continue }
                let reach: CGFloat = high ? 46 : -38
                let duration: TimeInterval = high ? 11 : 9
                let move = SKAction.moveBy(x: reach, y: 0, duration: duration)
                move.timingMode = .easeInEaseOut
                cloud.run(.repeatForever(.sequence([move, move.reversed()])), withKey: "drift")
            }
        }
    }

    func play() {
        videoNode?.play()
    }

    func pause() {
        videoNode?.pause()
    }

    /// Stops the player for good and lets go of it.
    func tearDown() {
        videoNode?.pause()
        looper?.disableLooping()
        player?.pause()
        player?.removeAllItems()
        looper = nil
        player = nil
        removeAllActions()
        for cloud in clouds {
            cloud.removeAllActions()
        }
    }
}
