import Foundation
import CoreGraphics
import CaptiveCore

/// Procedural lightning: a jagged bolt by midpoint displacement, with a few
/// forks, different every strike. Built once per strike, never per frame.
enum StormLightning {

    /// How a bolt looks for each loudness band: the tap fallback is the
    /// smallest, a full-voice declaration fills the screen.
    struct Look {
        let coreWidth: CGFloat
        let branches: Int
        let iterations: Int
        /// Sideways roughness, as a share of the bolt's length.
        let roughness: CGFloat
        /// Seconds the bolt lingers before it fades.
        let life: Double
        /// Extra bolts that rake the sky beside the main one.
        let companions: Int
        /// Radius of the crack it opens, in points.
        let crackRadius: CGFloat
        /// Size of the glow where it lands.
        let impactSize: CGFloat
        /// Peak screen flash alpha.
        let flash: CGFloat
        /// Camera shake amplitude, in points.
        let shake: CGFloat

        static func forBand(_ band: LoudnessBand) -> Look {
            switch band {
            case .tap:
                return Look(coreWidth: 1.6, branches: 1, iterations: 5, roughness: 0.14, life: 0.3,
                            companions: 0, crackRadius: 48, impactSize: 90, flash: 0.22, shake: 3)
            case .steady:
                return Look(coreWidth: 2.6, branches: 2, iterations: 6, roughness: 0.16, life: 0.42,
                            companions: 0, crackRadius: 72, impactSize: 150, flash: 0.42, shake: 6)
            case .strong:
                return Look(coreWidth: 4, branches: 4, iterations: 7, roughness: 0.17, life: 0.6,
                            companions: 1, crackRadius: 105, impactSize: 220, flash: 0.62, shake: 11)
            case .full:
                return Look(coreWidth: 6, branches: 6, iterations: 7, roughness: 0.18, life: 0.85,
                            companions: 3, crackRadius: 150, impactSize: 340, flash: 0.9, shake: 18)
            }
        }
    }

    /// The whole bolt (trunk and forks) as one path of open subpaths.
    static func path(from start: CGPoint, to end: CGPoint, roughness: CGFloat,
                     iterations: Int, branches: Int) -> CGPath {
        let length = hypot(end.x - start.x, end.y - start.y)
        let trunk = jagged(from: start, to: end, displacement: length * roughness, iterations: iterations)
        let path = CGMutablePath()
        add(trunk, to: path)

        let direction = atan2(end.y - start.y, end.x - start.x)
        if trunk.count > 4 {
            for _ in 0..<max(branches, 0) {
                let upper = max(2, trunk.count * 3 / 4)
                let index = Int.random(in: 1..<upper)
                let origin = trunk[index]
                let side: CGFloat = Bool.random() ? 1 : -1
                let angle = direction + side * CGFloat.random(in: 0.35...0.9)
                let reach = length * CGFloat.random(in: 0.12...0.3)
                let tip = CGPoint(x: origin.x + cos(angle) * reach, y: origin.y + sin(angle) * reach)
                let fork = jagged(from: origin, to: tip, displacement: reach * roughness * 1.2,
                                  iterations: max(3, iterations - 2))
                add(fork, to: path)
            }
        }
        return path
    }

    /// Midpoint displacement: split every segment, push the middle sideways
    /// by a random amount, halve the amount, repeat.
    static func jagged(from start: CGPoint, to end: CGPoint, displacement: CGFloat,
                       iterations: Int) -> [CGPoint] {
        var points = [start, end]
        var offset = max(displacement, 0)
        for _ in 0..<max(iterations, 0) {
            var next: [CGPoint] = []
            next.reserveCapacity(points.count * 2)
            for index in 0..<(points.count - 1) {
                let a = points[index]
                let b = points[index + 1]
                let dx = b.x - a.x
                let dy = b.y - a.y
                let length = max(hypot(dx, dy), 0.001)
                let push = CGFloat.random(in: -offset...offset)
                let middle = CGPoint(x: (a.x + b.x) / 2 - dy / length * push,
                                     y: (a.y + b.y) / 2 + dx / length * push)
                next.append(a)
                next.append(middle)
            }
            next.append(points[points.count - 1])
            points = next
            offset *= 0.52
        }
        return points
    }

    private static func add(_ points: [CGPoint], to path: CGMutablePath) {
        guard let first = points.first else { return }
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
    }
}
