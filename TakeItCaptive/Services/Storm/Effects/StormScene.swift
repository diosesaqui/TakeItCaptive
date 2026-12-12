import SpriteKit
import UIKit
import CaptiveCore

/// The storm itself: video (or drawn) sky, crack reveal, rain, rain on the
/// glass, lightning, flash, shake and the final light rays. Shown full screen
/// by `SpriteView` behind the round's SwiftUI layer; the lies, the card and
/// the mic are SwiftUI on top.
///
/// Layers, back to front (all inside the camera's view):
///   glass (SKEffectNode, rain-on-glass shader)
///     back    the next calmer stage, full screen
///     crop    the current stage, cropped by a mask with a soft hole punched
///             where each bolt landed, so the calmer sky shows through the
///             cracks (crack reveal). On a stage change the current stage
///             fades out over the calmer one (an alpha crossfade, never a
///             cut), then the calmer layer moves into the crop node and the
///             next calmer stage is put behind it.
///     veil    a black wash whose alpha follows the storm intensity
///     rims    the light at the edge of each crack
///   rain    SKEmitterNode; birth rate and wind ease down with intensity
///   rays    god rays, on the final break only
///   bolts   procedural lightning, unique every strike
///   flash   on the camera, so the shake never uncovers an edge
///
/// Why the mask is a punched texture rather than a union of crack sprites
/// over the calmer stage: an `SKCropNode` mask is all or nothing per pixel,
/// so a calmer layer living only inside crack sprites cannot crossfade to
/// full screen. Putting the current stage in the crop node, with holes, lets
/// the stage change be a plain alpha fade of one node.
///
/// Thermal guard: at `.serious` the glass shader goes first, then particle
/// birth rates are cut; at `.critical` they are cut further. The video and
/// the strike are never dropped. Reduce Motion: no camera shake, a softer
/// flash, half the rain, no swaying rays or drifting clouds; every strike
/// still shows.
final class StormScene: SKScene {

    // MARK: - Nodes

    private let textures: StormTextures
    private let cameraNode = SKCameraNode()
    private let glass = SKEffectNode()
    private let cropNode = SKCropNode()
    private let maskSprite = SKSpriteNode(color: .white, size: CGSize(width: 1, height: 1))
    private let veil = SKSpriteNode(color: .black, size: CGSize(width: 1, height: 1))
    private let rimLayer = SKNode()
    private let rain = SKEmitterNode()
    private let rayLayer = SKNode()
    private let boltLayer = SKNode()
    private let flash = SKSpriteNode(color: UIColor(red: 0.86, green: 0.91, blue: 1, alpha: 1),
                                     size: CGSize(width: 1, height: 1))
    private var frontLayer: StormStageLayer
    private var backLayer: StormStageLayer?
    private var rims: [SKSpriteNode] = []

    // MARK: - State

    private struct Crack {
        /// Scene coordinates.
        let center: CGPoint
        let radius: CGFloat
        /// Radius multipliers around the hole, so every crack is ragged.
        let shape: [CGFloat]
        let rotation: CGFloat
    }

    private var cracks: [Crack] = []
    private var intensity: Double = 1
    private var targetStage: StormStage
    private var isTransitioning = false
    private var transitionRemaining: TimeInterval = 0
    /// Cracks that existed when the running crossfade started; the rest
    /// carry over to the next stage.
    private var cracksAtTransitionStart = 0
    private var lastUpdate: TimeInterval = 0
    private var rainBirth: CGFloat = 0
    private var rainBirthTarget: CGFloat = 0
    private var wind: CGFloat = 0.3
    private var windTarget: CGFloat = 0.3
    private var thermalState: ProcessInfo.ThermalState = .nominal
    private var reduceMotion: Bool
    private var raysShown = false
    private var isSetUp = false
    private var isTornDown = false

    /// Glass shader strength when it is on.
    private static let glassStrength: Float = 0.75

    // MARK: - Init

    /// - Parameter stage: the stage the storm starts at (raging for a full storm).
    init(stage: StormStage = .raging, reduceMotion: Bool) {
        let textures = StormTextures()
        self.textures = textures
        self.reduceMotion = reduceMotion
        self.targetStage = stage
        self.frontLayer = StormStageLayer(stage: stage, textures: textures, reduceMotion: reduceMotion)
        if stage != .breaking {
            self.backLayer = StormStageLayer(stage: stage.calmer, textures: textures, reduceMotion: reduceMotion)
        } else {
            self.backLayer = nil
        }
        super.init(size: CGSize(width: 390, height: 844))
        scaleMode = .resizeFill
        anchorPoint = .zero
        backgroundColor = StormTextures.color(0x06080D)
        buildTree()
        isSetUp = true
        layoutAll()
        setIntensity(1, animated: false)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    private func buildTree() {
        addChild(cameraNode)
        camera = cameraNode

        glass.zPosition = 0
        glass.shouldRasterize = false
        glass.shader = Self.makeGlassShader()
        addChild(glass)

        if let backLayer {
            backLayer.zPosition = 0
            glass.addChild(backLayer)
        }
        cropNode.zPosition = 1
        cropNode.maskNode = maskSprite
        frontLayer.zPosition = 0
        cropNode.addChild(frontLayer)
        glass.addChild(cropNode)

        veil.zPosition = 2
        veil.alpha = 0
        glass.addChild(veil)

        rimLayer.zPosition = 3
        glass.addChild(rimLayer)

        rain.zPosition = 10
        configureRain()
        addChild(rain)

        rayLayer.zPosition = 15
        addChild(rayLayer)

        boltLayer.zPosition = 20
        addChild(boltLayer)

        flash.zPosition = 100
        flash.alpha = 0
        flash.blendMode = .add
        cameraNode.addChild(flash)

        applyQualitySettings()
    }

    private func configureRain() {
        rain.particleTexture = textures.rainStreak
        rain.particleBirthRate = 0
        rain.particleLifetime = 1.1
        rain.particleLifetimeRange = 0.25
        rain.particleSpeed = 1150
        rain.particleSpeedRange = 260
        rain.particleAlpha = 0.3
        rain.particleAlphaRange = 0.14
        rain.particleScale = 0.55
        rain.particleScaleRange = 0.25
        rain.particleColor = .white
        rain.particleColorBlendFactor = 1
        rain.particleBlendMode = .add
        rain.emissionAngleRange = 0.03
        rain.particleRotationRange = 0
    }

    // MARK: - Scene life

    override func didMove(to view: SKView) {
        super.didMove(to: view)
        layoutAll()
        setActive(true)
    }

    override func willMove(from view: SKView) {
        super.willMove(from: view)
        setActive(false)
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard isSetUp else { return }
        layoutAll()
    }

    /// Resumes or pauses the video loops (the app going to the background
    /// pauses the view; the loops are restarted here when it comes back).
    func setActive(_ active: Bool) {
        guard !isTornDown else { return }
        if active {
            frontLayer.play()
            backLayer?.play()
        } else {
            frontLayer.pause()
            backLayer?.pause()
        }
    }

    /// Stops the players and every running effect. The scene is unusable after.
    func tearDown() {
        guard !isTornDown else { return }
        isTornDown = true
        frontLayer.tearDown()
        backLayer?.tearDown()
        rain.particleBirthRate = 0
        removeAllActions()
        boltLayer.removeAllChildren()
        isPaused = true
    }

    private func layoutAll() {
        let size = self.size
        guard size.width > 0, size.height > 0 else { return }
        let center = CGPoint(x: size.width / 2, y: size.height / 2)

        cameraNode.position = center
        flash.size = CGSize(width: size.width * 1.3, height: size.height * 1.3)
        flash.position = .zero

        frontLayer.layout(size: size)
        backLayer?.layout(size: size)

        maskSprite.size = size
        maskSprite.position = center
        renderMask()

        veil.size = CGSize(width: size.width * 1.3, height: size.height * 1.3)
        veil.position = center

        rain.position = CGPoint(x: size.width / 2, y: size.height + 40)
        rain.particlePositionRange = CGVector(dx: size.width * 1.8, dy: 0)
        rain.particleLifetime = max(0.6, (size.height + 120) / 1150 * 1.1)

        if raysShown {
            rayLayer.removeAllChildren()
            raysShown = false
            showRays()
        }
    }

    // MARK: - Settings

    func setReduceMotion(_ value: Bool) {
        guard value != reduceMotion else { return }
        reduceMotion = value
        applyQualitySettings()
    }

    /// From `ProcessInfo.thermalStateDidChangeNotification`.
    func setThermalState(_ state: ProcessInfo.ThermalState) {
        thermalState = state
        applyQualitySettings()
    }

    /// The glass shader goes first under heat; particles are cut after.
    private var particleFactor: CGFloat {
        var factor: CGFloat = reduceMotion ? 0.5 : 1
        switch thermalState {
        case .serious: factor *= 0.55
        case .critical: factor *= 0.3
        default: break
        }
        return factor
    }

    private func applyQualitySettings() {
        let hot = thermalState == .serious || thermalState == .critical
        glass.shouldEnableEffects = !hot
    }

    // MARK: - Intensity and stages

    /// 1 is the full storm, 0 is broken. Drives the stage, the veil, the rain
    /// and the partial crossfade toward the calmer stage.
    func setIntensity(_ value: Double, animated: Bool = true) {
        intensity = min(max(value, 0), 1)
        targetStage = StormStage.forIntensity(intensity)
        let duration: TimeInterval = animated ? 0.8 : 0

        veil.removeAction(forKey: "veil")
        let veilAlpha = CGFloat(0.3 * intensity)
        if duration > 0 {
            veil.run(.fadeAlpha(to: veilAlpha, duration: duration), withKey: "veil")
        } else {
            veil.alpha = veilAlpha
        }

        rainBirthTarget = targetStage == .breaking ? 0 : CGFloat(440 * pow(intensity, 1.4))
        windTarget = CGFloat(0.05 + 0.3 * intensity)
        if !animated {
            rainBirth = rainBirthTarget
            wind = windTarget
            applyRain()
        }

        if !isTransitioning {
            if frontLayer.stage != targetStage {
                beginTransition()
            } else {
                settleFrontAlpha(animated: animated)
            }
        }
    }

    /// Within a stage, each strike already lets a little of the calmer sky
    /// through: the current stage loses up to a third of its alpha before
    /// the stage changes.
    private func settleFrontAlpha(animated: Bool) {
        let alpha = CGFloat(1 - 0.35 * fractionThroughStage())
        cropNode.removeAction(forKey: "fade")
        if animated {
            cropNode.run(.fadeAlpha(to: alpha, duration: 0.8), withKey: "fade")
        } else {
            cropNode.alpha = alpha
        }
    }

    /// How far the intensity has moved through the current stage's band,
    /// 0 at its stormy edge and 1 at its calm edge.
    private func fractionThroughStage() -> Double {
        let third = 1.0 / 3.0
        let top: Double
        switch frontLayer.stage {
        case .raging: top = 1
        case .building: top = 2 * third
        case .gathering: top = third
        case .breaking: return 0
        }
        return min(max((top - intensity) / third, 0), 1)
    }

    private func beginTransition() {
        guard frontLayer.stage != .breaking, backLayer != nil else { return }
        isTransitioning = true
        cracksAtTransitionStart = cracks.count
        // Skipping several stages at once (a short comeback round) runs the
        // steps faster.
        let steps = max(1, targetStage.calmness - frontLayer.stage.calmness)
        let duration: TimeInterval = steps > 1 ? 0.7 : 1.2
        transitionRemaining = duration
        cropNode.removeAction(forKey: "fade")
        cropNode.run(.fadeAlpha(to: 0, duration: duration), withKey: "fade")
        for rim in rims {
            rim.run(.sequence([.fadeOut(withDuration: duration), .removeFromParent()]))
        }
        rims.removeAll()
    }

    /// The calmer stage now fills the screen: it becomes the current stage
    /// (the same node and player, so nothing jumps) and the next calmer
    /// stage goes behind it.
    private func completeTransition() {
        isTransitioning = false
        guard let calmer = backLayer else { return }
        let old = frontLayer
        old.tearDown()
        old.removeFromParent()

        calmer.removeFromParent()
        calmer.zPosition = 0
        cropNode.addChild(calmer)
        frontLayer = calmer
        cropNode.removeAction(forKey: "fade")
        cropNode.alpha = 1

        cracks = Array(cracks.dropFirst(min(cracksAtTransitionStart, cracks.count)))
        cracksAtTransitionStart = 0
        renderMask()

        if calmer.stage != .breaking {
            let next = StormStageLayer(stage: calmer.stage.calmer, textures: textures, reduceMotion: reduceMotion)
            next.zPosition = 0
            next.layout(size: size)
            glass.addChild(next)
            next.play()
            backLayer = next
        } else {
            backLayer = nil
            cracks.removeAll()
            renderMask()
            showRays()
        }

        if frontLayer.stage != targetStage {
            beginTransition()
        } else {
            settleFrontAlpha(animated: true)
        }
    }

    // MARK: - Update

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdate == 0 ? 1.0 / 60.0 : min(max(currentTime - lastUpdate, 0), 0.1)
        lastUpdate = currentTime

        let ease = CGFloat(min(1.0, dt * 1.2))
        rainBirth += (rainBirthTarget - rainBirth) * ease
        wind += (windTarget - wind) * ease
        applyRain()

        if isTransitioning {
            transitionRemaining -= dt
            if transitionRemaining <= 0 {
                completeTransition()
            }
        }
    }

    private func applyRain() {
        rain.particleBirthRate = rainBirth * particleFactor
        rain.emissionAngle = -CGFloat.pi / 2 - wind
        rain.particleRotation = -wind
    }

    // MARK: - Strike

    /// A point in window (SwiftUI `.global`) coordinates, in the scene's
    /// coordinates. SpriteKit's origin is bottom left; the view's is top left.
    func scenePoint(fromGlobal point: CGPoint) -> CGPoint {
        guard let view else {
            return CGPoint(x: point.x, y: size.height - point.y)
        }
        let inView = view.convert(point, from: nil)
        return convertPoint(fromView: inView)
    }

    /// Lightning lands on `globalPoint` (where the lie sits, in window
    /// coordinates), sized by the loudness band, with a crack, a flash and a
    /// shake.
    func strike(atGlobal globalPoint: CGPoint?, band: LoudnessBand) {
        guard !isTornDown else { return }
        let target: CGPoint
        if let globalPoint {
            target = scenePoint(fromGlobal: globalPoint)
        } else {
            target = CGPoint(x: size.width * 0.5, y: size.height * 0.72)
        }
        let look = StormLightning.Look.forBand(band)

        let start: CGPoint
        if band == .tap {
            start = CGPoint(x: target.x + CGFloat.random(in: -50...50),
                            y: min(size.height + 20, target.y + 240))
        } else {
            start = CGPoint(x: target.x + CGFloat.random(in: -size.width * 0.22...size.width * 0.22),
                            y: size.height + 30)
        }
        addBolt(from: start, to: target, look: look, widthScale: 1)

        for _ in 0..<look.companions {
            let end = CGPoint(x: CGFloat.random(in: size.width * 0.05...size.width * 0.95),
                              y: CGFloat.random(in: size.height * 0.3...size.height * 0.7))
            let from = CGPoint(x: end.x + CGFloat.random(in: -80...80), y: size.height + 30)
            addBolt(from: from, to: end, look: look, widthScale: 0.55)
        }

        addImpact(at: target, look: look)
        addCrack(at: target, radius: look.crackRadius)
        flashScreen(look: look, band: band)
        if !reduceMotion {
            shake(amplitude: look.shake)
        }
    }

    private func addBolt(from start: CGPoint, to end: CGPoint, look: StormLightning.Look, widthScale: CGFloat) {
        let path = StormLightning.path(from: start, to: end, roughness: look.roughness,
                                       iterations: look.iterations, branches: look.branches)
        let width = look.coreWidth * widthScale

        let halo = SKShapeNode(path: path)
        halo.strokeColor = UIColor(red: 0.62, green: 0.74, blue: 1, alpha: 0.32)
        halo.fillColor = .clear
        halo.lineWidth = width * 5
        halo.lineCap = .round
        halo.lineJoin = .round
        halo.blendMode = .add

        let core = SKShapeNode(path: path)
        core.strokeColor = .white
        core.fillColor = .clear
        core.lineWidth = width
        core.lineCap = .round
        core.lineJoin = .round
        core.blendMode = .add

        let bolt = SKNode()
        bolt.addChild(halo)
        bolt.addChild(core)
        boltLayer.addChild(bolt)
        bolt.run(.sequence([
            .wait(forDuration: 0.06),
            .fadeAlpha(to: 0.25, duration: 0.04),
            .fadeAlpha(to: 1, duration: 0.04),
            .wait(forDuration: 0.08),
            .fadeOut(withDuration: look.life),
            .removeFromParent(),
        ]))
    }

    private func addImpact(at point: CGPoint, look: StormLightning.Look) {
        let glow = SKSpriteNode(texture: textures.softDot)
        glow.size = CGSize(width: look.impactSize, height: look.impactSize)
        glow.position = point
        glow.color = UIColor(red: 1, green: 0.95, blue: 0.82, alpha: 1)
        glow.colorBlendFactor = 1
        glow.blendMode = .add
        glow.alpha = 0.95
        boltLayer.addChild(glow)
        glow.run(.sequence([
            .group([.scale(to: 1.4, duration: 0.55), .fadeOut(withDuration: 0.55)]),
            .removeFromParent(),
        ]))
    }

    private func addCrack(at point: CGPoint, radius: CGFloat) {
        // Once the sky is breaking there is nothing calmer to reveal.
        guard frontLayer.stage != .breaking || isTransitioning else { return }
        let count = 13
        var shape: [CGFloat] = []
        shape.reserveCapacity(count)
        for _ in 0..<count {
            shape.append(CGFloat.random(in: 0.62...1.08))
        }
        cracks.append(Crack(center: point, radius: radius, shape: shape,
                            rotation: CGFloat.random(in: 0...(2 * CGFloat.pi))))
        renderMask()

        // The light at the crack's edge, which also softens the mask's hard edge.
        let rim = SKSpriteNode(texture: textures.ring)
        rim.size = CGSize(width: radius * 2.5, height: radius * 2.5)
        rim.position = point
        rim.color = UIColor(red: 1, green: 0.92, blue: 0.76, alpha: 1)
        rim.colorBlendFactor = 1
        rim.blendMode = .add
        rim.alpha = 0.95
        rimLayer.addChild(rim)
        rim.run(.fadeAlpha(to: 0.32, duration: 1.3))
        rims.append(rim)
    }

    /// Redraws the current stage's mask: opaque everywhere, with a hole per
    /// crack. Drawn small (a quarter of the scene's points) and stretched;
    /// only on a strike or a resize, never per frame.
    private func renderMask() {
        let size = self.size
        guard size.width > 0, size.height > 0 else { return }
        guard !cracks.isEmpty else {
            maskSprite.texture = nil
            maskSprite.color = .white
            maskSprite.colorBlendFactor = 1
            maskSprite.size = size
            return
        }
        let factor: CGFloat = 4
        let pixels = CGSize(width: max(1, ceil(size.width / factor)), height: max(1, ceil(size.height / factor)))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let cracks = self.cracks
        let image = UIGraphicsImageRenderer(size: pixels, format: format).image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor.white.cgColor)
            cg.fill(CGRect(origin: .zero, size: pixels))
            cg.setBlendMode(.clear)
            for crack in cracks {
                // Image space is top left; the scene's is bottom left.
                let center = CGPoint(x: crack.center.x / factor, y: (size.height - crack.center.y) / factor)
                let radius = crack.radius / factor
                let path = CGMutablePath()
                for (index, scale) in crack.shape.enumerated() {
                    let angle = crack.rotation + CGFloat(index) / CGFloat(crack.shape.count) * 2 * CGFloat.pi
                    let point = CGPoint(x: center.x + cos(angle) * radius * scale,
                                        y: center.y + sin(angle) * radius * scale)
                    if index == 0 {
                        path.move(to: point)
                    } else {
                        path.addLine(to: point)
                    }
                }
                path.closeSubpath()
                cg.addPath(path)
                cg.fillPath()
            }
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        maskSprite.texture = texture
        maskSprite.colorBlendFactor = 0
        maskSprite.size = size
    }

    private func flashScreen(look: StormLightning.Look, band: LoudnessBand) {
        flash.removeAllActions()
        flash.alpha = look.flash * (reduceMotion ? 0.45 : 1)
        flash.run(.fadeOut(withDuration: band == .full ? 0.7 : 0.32))
    }

    private func shake(amplitude: CGFloat) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        var amount = amplitude
        var steps: [SKAction] = []
        steps.reserveCapacity(8)
        for _ in 0..<6 {
            let offset = CGPoint(x: CGFloat.random(in: -amount...amount), y: CGFloat.random(in: -amount...amount))
            steps.append(.move(to: CGPoint(x: center.x + offset.x, y: center.y + offset.y), duration: 0.035))
            amount *= 0.72
        }
        steps.append(.move(to: center, duration: 0.05))
        cameraNode.removeAction(forKey: "shake")
        cameraNode.position = center
        cameraNode.run(.sequence(steps), withKey: "shake")
    }

    // MARK: - The break

    /// The final break: the clouds part into gold and light rays fall from
    /// the sun. Safe to call more than once.
    func breakStorm() {
        setIntensity(0, animated: true)
    }

    private func showRays() {
        guard !raysShown, size.width > 0 else { return }
        raysShown = true
        let sun = CGPoint(x: size.width * 0.5, y: size.height * 0.86)
        let gold = UIColor(red: 1, green: 0.84, blue: 0.52, alpha: 1)

        let glow = SKSpriteNode(texture: textures.softDot)
        glow.size = CGSize(width: size.width * 1.3, height: size.width * 1.3)
        glow.position = sun
        glow.color = gold
        glow.colorBlendFactor = 1
        glow.blendMode = .add
        glow.alpha = 0
        rayLayer.addChild(glow)
        glow.run(.fadeAlpha(to: 0.6, duration: 1.2))

        let count = 7
        for index in 0..<count {
            let ray = SKSpriteNode(texture: textures.ray)
            ray.anchorPoint = CGPoint(x: 0.5, y: 1)
            ray.position = sun
            ray.size = CGSize(width: size.width * CGFloat.random(in: 0.16...0.28), height: size.height * 1.15)
            ray.zRotation = (CGFloat(index) / CGFloat(count - 1) - 0.5) * 1.5 + CGFloat.random(in: -0.06...0.06)
            ray.color = gold
            ray.colorBlendFactor = 1
            ray.blendMode = .add
            ray.alpha = 0
            rayLayer.addChild(ray)
            let peak = CGFloat.random(in: 0.18...0.32)
            ray.run(.sequence([
                .wait(forDuration: 0.1 * Double(index)),
                .fadeAlpha(to: peak, duration: 1.1),
            ]))
            guard !reduceMotion else { continue }
            let breathe = SKAction.sequence([
                .fadeAlpha(to: peak * 0.55, duration: 2.4 + Double(index) * 0.2),
                .fadeAlpha(to: peak, duration: 2.4 + Double(index) * 0.2),
            ])
            let sway = SKAction.sequence([
                .rotate(byAngle: 0.04, duration: 4),
                .rotate(byAngle: -0.04, duration: 4),
            ])
            ray.run(.sequence([.wait(forDuration: 1.3), .repeatForever(.group([breathe, sway]))]))
        }
    }

    // MARK: - Rain on glass

    /// Droplets sliding down the glass, each a small lens that bends the sky
    /// behind it. Kept simple: one texture read per pixel.
    private static func makeGlassShader() -> SKShader {
        let source = """
        void main() {
            vec2 uv = v_tex_coord;
            vec2 grid = vec2(7.0, 12.0);
            vec2 cellId = floor(uv * grid);
            vec2 inCell = fract(uv * grid) - 0.5;
            float n = fract(sin(dot(cellId, vec2(12.9898, 78.233))) * 43758.5453);
            float m = fract(n * 17.13);
            float slide = fract(u_time * (0.03 + m * 0.05) + n);
            vec2 center = vec2((m - 0.5) * 0.5, 0.45 - slide * 0.9);
            vec2 d = inCell - center;
            float radius = 0.1 + 0.08 * n;
            float drop = (1.0 - smoothstep(radius * 0.35, radius, length(d))) * step(0.45, n);
            vec2 bend = (d / grid) * drop * u_strength * 0.9;
            vec4 color = texture2D(u_texture, uv - bend);
            color.rgb = color.rgb + drop * u_strength * 0.035;
            gl_FragColor = color;
        }
        """
        let shader = SKShader(source: source)
        shader.uniforms = [SKUniform(name: "u_strength", float: glassStrength)]
        return shader
    }
}
