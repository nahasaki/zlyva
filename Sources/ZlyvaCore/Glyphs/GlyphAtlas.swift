import CoreGraphics
import Dispatch

/// All glyphs in one image of signed distances, which stays sharp at any size.
public struct GlyphAtlas: Sendable {
    /// Distance, in atlas pixels, covered by the range from 128 to 255.
    static let spread = 12.0
    private static let oversampling = 2

    /// The Zlyva set, built once per process.
    public static let standard = GlyphAtlas(source: HandDrawnGlyphs())

    public let count: Int
    public let columns = 8
    public let rows: Int
    public let cellWidth = 96
    public let cellHeight = 120
    /// 128 is the edge, higher is inside. Row 0 is the top.
    public let pixels: [UInt8]

    public init(source: some GlyphSource) {
        count = source.count
        rows = max(8, (source.count + 7) / 8)
        let (columns, cellWidth, cellHeight) = (columns, cellWidth, cellHeight)
        let stride = columns * cellWidth
        var result = [UInt8](repeating: 0, count: stride * rows * cellHeight)
        result.withUnsafeMutableBufferPointer { buffer in
            nonisolated(unsafe) let output = buffer
            DispatchQueue.concurrentPerform(iterations: source.count) { index in
                let cell = Self.distances(source.outline(at: index), width: cellWidth, height: cellHeight)
                let origin = index / columns * cellHeight * stride + index % columns * cellWidth
                for y in 0..<cellHeight {
                    for x in 0..<cellWidth { output[origin + y * stride + x] = cell[y * cellWidth + x] }
                }
            }
        }
        pixels = result
    }

    private static func distances(_ outline: CGPath, width: Int, height: Int) -> [UInt8] {
        let scale = oversampling
        let (wide, high) = (width * scale, height * scale)
        let inside = rasterize(outline, width: wide, height: high).map { $0 > 127 }
        let toInk = squaredDistances(to: true, in: inside, width: wide, height: high)
        let toBlank = squaredDistances(to: false, in: inside, width: wide, height: high)
        return (0..<width * height).map { index in
            let x = index % width * scale + scale / 2, y = index / width * scale + scale / 2
            let at = y * wide + x
            let distance = (toBlank[at].squareRoot() - toInk[at].squareRoot()) / Double(scale)
            return UInt8(min(max(128 + distance / spread * 127, 0), 255))
        }
    }

    /// Exact Euclidean distance transform: columns first, then rows.
    private static func squaredDistances(to target: Bool, in inside: [Bool], width: Int, height: Int) -> [Double] {
        let far = Double(width * width + height * height)
        var grid = inside.map { $0 == target ? 0 : far }
        for x in 0..<width { transform(&grid, start: x, step: width, count: height) }
        for y in 0..<height { transform(&grid, start: y * width, step: 1, count: width) }
        return grid
    }

    /// Lower envelope of parabolas (Felzenszwalb and Huttenlocher).
    private static func transform(_ grid: inout [Double], start: Int, step: Int, count: Int) {
        let values = (0..<count).map { grid[start + $0 * step] }
        var centres = [0]
        var bounds = [-Double.infinity]
        for q in 1..<count {
            var crossing = 0.0
            while let p = centres.last {
                crossing = (values[q] + Double(q * q) - values[p] - Double(p * p)) / Double(2 * (q - p))
                if crossing > bounds[bounds.count - 1] { break }
                centres.removeLast()
                bounds.removeLast()
            }
            centres.append(q)
            bounds.append(centres.count == 1 ? -.infinity : crossing)
        }
        var k = 0
        for q in 0..<count {
            while k + 1 < centres.count, bounds[k + 1] < Double(q) { k += 1 }
            let offset = Double(q - centres[k])
            grid[start + q * step] = offset * offset + values[centres[k]]
        }
    }
}

/// Coverage of an outline given in the unit square, 0 to 255. Row 0 is the top.
func rasterize(_ outline: CGPath, width: Int, height: Int) -> [UInt8] {
    var pixels = [UInt8](repeating: 0, count: width * height)
    pixels.withUnsafeMutableBytes { buffer in
        guard let context = CGContext(
            data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return }
        context.scaleBy(x: CGFloat(width), y: CGFloat(height))
        context.addPath(outline)
        context.setFillColor(gray: 1, alpha: 1)
        context.fillPath()
    }
    return pixels
}
