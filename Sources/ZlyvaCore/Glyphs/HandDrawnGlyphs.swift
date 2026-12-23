import CoreGraphics

/// The original Zlyva set: angular digits, fragments of Ukrainian letters, and
/// invented signs, all crossed by one thin slanted slit like a stencil.
public struct HandDrawnGlyphs: GlyphSource {
    private static let strokeWidth = 0.14
    private static let slitWidth = 0.05
    /// Cell height when its width is 1.
    private static let height = Double(RainGrid.cellAspect)
    private static let margin = 0.15

    /// Each glyph is a list of strokes. A stroke is a run of points written as
    /// two digits: x from 0 to 8, then y from 0 (top) to 9 (bottom).
    private static let drawings: [[String]] = digits + letterFragments + signs

    private static let digits: [[String]] = [
        ["20 60 82 87 69 29 07 02 20", "44 45"],
        ["12 40 49", "09 89"],
        ["02 20 60 82 84 09 89"],
        ["00 80 44 64 86 87 69 29 07"],
        ["50 06 86", "63 69"],
        ["80 00 04 64 86 87 69 09"],
        ["70 30 03 07 29 69 87 86 64 04"],
        ["00 80 82 39", "15 75"],
        ["20 60 82 64 24 02 20", "24 06 07 29 69 87 86 64"],
        ["84 24 02 20 60 82 86 59 19"],
    ]

    private static let letterFragments: [[String]] = [
        ["40 49", "00 44 09", "80 55"],
        ["43 49", "10 11", "70 71", "19 79"],
        ["80 30 03 06 39 89", "04 54"],
        ["09 02 72 70", "29 49"],
        ["00 07 87", "40 47", "80 89"],
        ["00 09", "04 34", "50 32 37 59 79 87 82 70 50"],
        ["89 80 20 02 03 25 85", "45 09"],
        ["40 49", "22 62 84 85 67 27 05 04 22"],
        ["80 00 09 69 87 85 64 24"],
        ["09 07 87 89", "17 30 60 67"],
        ["09 30 80 89"],
        ["00 09 80", "85 89"],
        ["00 07 77", "60 67", "77 79"],
        ["00 03 25 85", "80 89"],
        ["00 09 89 83", "43 49"],
        ["09 00 80 85"],
        ["09 00 70", "48 78"],
        ["01 20 60 82 63 43", "64 86 87 69 29 08"],
        ["00 09", "80 04 49"],
        ["00 35", "80 29 09"],
        ["00 89", "80 53", "36 09"],
        ["00 09 59 87 86 64 04"],
        ["09 00 45 80 84"],
        ["00 09", "04 84 89"],
    ]

    private static let signs: [[String]] = [
        ["40 84 49 04 40", "43 46"],
        ["00 80 89 09 00", "40 44"],
        ["20 23", "60 63", "06 86", "29 69"],
        ["00 40 44 84 89", "05 09"],
        ["80 84 44 49 09", "00 02"],
        ["02 20 42 60 82", "04 84", "07 29 47 69 87"],
        ["40 09 89 40", "46 47"],
        ["00 45 80", "45 49", "19 79"],
        ["00 09", "30 39", "60 64 84 89"],
        ["04 84", "40 42", "47 49"],
        ["00 80", "03 53", "06 86", "09 39"],
        ["09 05 50 80", "49 46 63 83"],
        ["20 02 07 29", "60 82 87 69", "44 45"],
        ["00 04 84 80", "44 49", "19 79"],
        ["04 40 84", "09 45 89"],
        ["00 44 80", "05 49 85"],
        ["40 49", "04 84", "60 80 82"],
        ["87 89 09 00 80 85 35 33 53"],
        ["00 09 89", "30 36 86", "60 63 83"],
        ["20 60 64 24 20", "44 49", "27 67"],
        ["40 00 05", "49 89 84", "35 54"],
        ["20 26", "63 69", "03 83", "06 86"],
        ["00 80 09 89 00"],
        ["40 05 07 29 69 87 85 40"],
        ["00 09", "00 83 06"],
        ["80 09", "10 22", "67 79"],
        ["00 06 39 59 86 80", "40 49"],
        ["00 80 84", "40 44 04 09 89"],
        ["49 44", "04 00 80 84", "22 62"],
        ["00 80 83 03 06 86 89 09"],
    ]

    public init() {}

    public var count: Int { Self.drawings.count }

    public func outline(at index: Int) -> CGPath {
        let roundEnds = index % 3 == 0
        var ink: CGPath = CGMutablePath()
        for stroke in Self.drawings[index] {
            let points = stroke.split(separator: " ").map(Self.point)
            for (start, end) in zip(points, points.dropFirst()) {
                ink = ink.union(Self.bar(from: start, to: end))
            }
            // Round discs fill the corners. Free ends stay flat unless the glyph is a round one.
            let isLoop = points.first == points.last
            for point in roundEnds || isLoop ? points[...] : points.dropFirst().dropLast() {
                ink = ink.union(Self.disc(at: point))
            }
        }
        let outline = ink.subtracting(Self.slit(for: index))
        var toUnitSquare = CGAffineTransform(scaleX: 1, y: 1 / Self.height)
        return outline.copy(using: &toUnitSquare) ?? outline
    }

    private static func point(_ digits: Substring) -> CGPoint {
        let values = digits.compactMap(\.wholeNumberValue)
        return CGPoint(
            x: margin + Double(values[0]) / 8 * (1 - 2 * margin),
            y: height - margin - Double(values[1]) / 9 * (height - 2 * margin)
        )
    }

    private static func bar(from start: CGPoint, to end: CGPoint) -> CGPath {
        let line = CGMutablePath()
        line.addLines(between: [start, end])
        return line.copy(strokingWithWidth: strokeWidth, lineCap: .butt, lineJoin: .miter, miterLimit: 2)
    }

    private static func disc(at point: CGPoint) -> CGPath {
        let radius = strokeWidth / 2
        return CGPath(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: strokeWidth, height: strokeWidth), transform: nil)
    }

    /// One of five heights, so neighbouring glyphs are not cut at the same place.
    private static func slit(for index: Int) -> CGPath {
        let middle = height * (0.3 + 0.1 * Double(index * 2 % 5))
        let path = CGMutablePath()
        path.addLines(between: [CGPoint(x: -0.5, y: middle - 0.45), CGPoint(x: 1.5, y: middle + 0.45)])
        return path.copy(strokingWithWidth: slitWidth, lineCap: .butt, lineJoin: .miter, miterLimit: 2)
    }
}
