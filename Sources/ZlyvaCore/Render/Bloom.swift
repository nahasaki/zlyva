import Foundation

/// How much each blur scale adds to the glow. Sizes are measured in cells, so
/// the glow looks the same on both displays.
enum Bloom {
    private static let tightRadius: Float = 0.3, tightStrength: Float = 0.55
    private static let wideRadius: Float = 6, wideStrength: Float = 0.3

    /// Halvings needed before the coarsest level is a few pixels high.
    static func levels(height: Int) -> Int {
        max(2, Int(log2(Double(max(height, 1)) / 8)))
    }

    static func weights(levels: Int, cellPixels: Float) -> [Float] {
        // Blurring level n (1 is half size) reaches about 2^(n+1) output pixels.
        let radii = (1...levels).map { Float(1 << ($0 + 1)) / max(cellPixels, 1) }
        return zip(layer(radii, around: tightRadius, width: 0.8), layer(radii, around: wideRadius, width: 1.6)).map {
            $0 * tightStrength + $1 * wideStrength
        }
    }

    /// A bell curve over the logarithm of the radius, with a total of 1.
    private static func layer(_ radii: [Float], around centre: Float, width: Float) -> [Float] {
        let raw = radii.map { exp(-pow(log2($0 / centre) / width, 2)) }
        let total = max(raw.reduce(0, +), .leastNormalMagnitude)
        return raw.map { $0 / total }
    }
}
