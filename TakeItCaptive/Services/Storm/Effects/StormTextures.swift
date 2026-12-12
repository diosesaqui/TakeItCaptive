import SpriteKit
import UIKit
import CaptiveCore

/// The few small textures the storm scene draws everything with, generated
/// once in code (no image assets) and reused for every node: a soft dot, a
/// soft ring, a rain streak, a light ray, and one gradient sky per stage for
/// when the video loops are not bundled yet.
final class StormTextures {

    /// A white radial falloff: glows, impacts, the sun, fallback clouds.
    let softDot: SKTexture
    /// A soft white ring: the light at the edge of a crack.
    let ring: SKTexture
    /// A thin vertical streak, brightest at the bottom: one raindrop.
    let rainStreak: SKTexture
    /// A tall beam, bright at the top and center, fading down and to the sides.
    let ray: SKTexture

    private var skies: [StormStage: SKTexture] = [:]

    init() {
        softDot = SKTexture(image: Self.radial(size: 128, stops: [(0, 1), (0.45, 0.55), (1, 0)]))
        ring = SKTexture(image: Self.radial(size: 128, stops: [(0, 0), (0.55, 0.05), (0.78, 0.85), (1, 0)]))
        rainStreak = SKTexture(image: Self.streak())
        ray = SKTexture(image: Self.beam())
    }

    /// The gradient sky for a stage (drawn sky fallback).
    func sky(for stage: StormStage) -> SKTexture {
        if let cached = skies[stage] { return cached }
        let colors = Self.skyColors(stage)
        let texture = SKTexture(image: Self.vertical(colors: [colors.top, colors.middle, colors.bottom]))
        skies[stage] = texture
        return texture
    }

    /// The tint of the drifting cloud blobs over a drawn sky.
    static func cloudTint(_ stage: StormStage) -> UIColor {
        switch stage {
        case .raging: return color(0x2A3242)
        case .building: return color(0x5A6A80)
        case .gathering: return color(0xA4AEBB)
        case .breaking: return color(0xFFE3A1)
        }
    }

    // MARK: - Colors

    /// Dark slate for raging, grey-blue for building, soft grey for
    /// gathering, warm gold for breaking. Top, middle, bottom.
    static func skyColors(_ stage: StormStage) -> (top: UIColor, middle: UIColor, bottom: UIColor) {
        switch stage {
        case .raging: return (color(0x0E1219), color(0x1C2431), color(0x06080D))
        case .building: return (color(0x283445), color(0x46566C), color(0x161D29))
        case .gathering: return (color(0x5C6878), color(0x8A95A3), color(0x3A434F))
        case .breaking: return (color(0x46558C), color(0xF2C46E), color(0xE0893C))
        }
    }

    static func color(_ hex: UInt32, alpha: CGFloat = 1) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: alpha)
    }

    // MARK: - Drawing

    private static func renderer(_ size: CGSize) -> UIGraphicsImageRenderer {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format)
    }

    /// White with the given (location, alpha) stops from the center out.
    private static func radial(size: CGFloat, stops: [(CGFloat, CGFloat)]) -> UIImage {
        let side = CGSize(width: size, height: size)
        return renderer(side).image { context in
            let cg = context.cgContext
            let colors = stops.map { UIColor(white: 1, alpha: $0.1).cgColor } as CFArray
            let locations: [CGFloat] = stops.map { $0.0 }
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                            colors: colors, locations: locations) else { return }
            let center = CGPoint(x: size / 2, y: size / 2)
            cg.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                                  endCenter: center, endRadius: size / 2, options: [])
        }
    }

    private static func streak() -> UIImage {
        let size = CGSize(width: 4, height: 64)
        return renderer(size).image { context in
            let cg = context.cgContext
            let colors = [UIColor(white: 1, alpha: 0).cgColor, UIColor(white: 1, alpha: 1).cgColor] as CFArray
            let locations: [CGFloat] = [0, 1]
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                            colors: colors, locations: locations) else { return }
            cg.drawLinearGradient(gradient, start: CGPoint(x: 2, y: 0), end: CGPoint(x: 2, y: 64), options: [])
        }
    }

    private static func beam() -> UIImage {
        let size = CGSize(width: 64, height: 256)
        return renderer(size).image { context in
            let cg = context.cgContext
            let space = CGColorSpaceCreateDeviceRGB()
            let across = [UIColor(white: 1, alpha: 0).cgColor,
                          UIColor(white: 1, alpha: 1).cgColor,
                          UIColor(white: 1, alpha: 0).cgColor] as CFArray
            let acrossStops: [CGFloat] = [0, 0.5, 1]
            if let gradient = CGGradient(colorsSpace: space, colors: across, locations: acrossStops) {
                cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 64, y: 0), options: [])
            }
            // Keep the beam where the fade down allows it.
            cg.setBlendMode(.destinationIn)
            let down = [UIColor(white: 1, alpha: 1).cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray
            let downStops: [CGFloat] = [0, 1]
            if let gradient = CGGradient(colorsSpace: space, colors: down, locations: downStops) {
                cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: 256), options: [])
            }
        }
    }

    private static func vertical(colors: [UIColor]) -> UIImage {
        let size = CGSize(width: 4, height: 256)
        return renderer(size).image { context in
            let cg = context.cgContext
            let cgColors = colors.map { $0.cgColor } as CFArray
            let locations: [CGFloat] = [0, 0.55, 1]
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                            colors: cgColors, locations: locations) else { return }
            cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: 256), options: [])
        }
    }
}
