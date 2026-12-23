import Foundation

/// Places streams at different distances and flies the camera forward through them.
public struct DepthSpace: Sendable {
    private static let range: ClosedRange<Float> = 0.3...4
    private static let travelPerSecond = 0.15
    private static let driftWidth = 0.05, driftSeconds = 40.0
    private static let longestStep = 0.1

    private let aspect: Float
    private var random: SeededRandom
    private var places: [SIMD2<Float>] = [] // x and distance
    private var time = 0.0

    public init(streams: Int, aspect: Float, seed: UInt64) {
        self.aspect = aspect
        random = SeededRandom(seed: seed)
        for _ in 0..<streams {
            places.append([newX(), .random(in: Self.range, using: &random)])
        }
    }

    /// Anywhere across the view at the far end.
    private mutating func newX() -> Float {
        let half = aspect * Self.range.upperBound / 2
        return .random(in: -half...half, using: &random)
    }

    public mutating func advance(by seconds: Double, speed: Double) {
        guard seconds > 0 else { return }
        let step = min(seconds, Self.longestStep) * speed
        time += step
        for index in places.indices {
            places[index].y -= Float(step * Self.travelPerSecond)
            if places[index].y < Self.range.lowerBound {
                places[index].y += Self.range.upperBound - Self.range.lowerBound
                places[index].x = newX()
            }
        }
    }

    /// Centre of the stream as seen from the camera; `z` is the distance.
    public func position(of stream: Int) -> SIMD3<Float> {
        let angle = 2 * Double.pi * time / Self.driftSeconds
        let place = places[stream]
        return [place.x - Float(Self.driftWidth * sin(angle)), Float(Self.driftWidth / 2 * (1 - cos(angle))), place.y]
    }

    /// Streams appear out of the dark and vanish before they reach the camera.
    public static func fade(distance: Float) -> Float {
        smoothstep(0.35, 0.7, distance) * (1 - smoothstep(2.5, 4, distance))
    }
}
