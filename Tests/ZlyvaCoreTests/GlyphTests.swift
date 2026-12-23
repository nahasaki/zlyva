import CoreGraphics
import Testing
@testable import ZlyvaCore

private struct SquareGlyph: GlyphSource {
    let count = 1
    func outline(at index: Int) -> CGPath {
        CGPath(rect: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5), transform: nil)
    }
}

struct GlyphTests {
    private static let atlas = GlyphAtlas(source: HandDrawnGlyphs())
    private let glyphs = HandDrawnGlyphs()

    private func ink(_ index: Int, width: Int, height: Int) -> [Bool] {
        rasterize(glyphs.outline(at: index), width: width, height: height).map { $0 > 127 }
    }

    @Test func hasSixtyFourGlyphs() {
        #expect(glyphs.count == 64)
    }

    @Test(arguments: 0..<64)
    func everyGlyphIsUsable(index: Int) {
        let outline = glyphs.outline(at: index)
        #expect(!outline.isEmpty)
        #expect(CGRect(x: 0, y: 0, width: 1, height: 1).contains(outline.boundingBoxOfPath))
        let pixels = ink(index, width: 96, height: 120)
        let share = Double(pixels.filter { $0 }.count) / Double(pixels.count)
        #expect((0.12...0.5).contains(share), "ink \(share)")
    }

    @Test func glyphsAreDistinct() {
        let all = (0..<glyphs.count).map { ink($0, width: 24, height: 30) }
        for a in all.indices {
            for b in all.indices where b > a {
                let different = zip(all[a], all[b]).filter { $0 != $1 }.count
                #expect(Double(different) / 720 >= 0.08, "glyphs \(a) and \(b)")
            }
        }
    }

    @Test func atlasMarksInside() {
        let atlas = GlyphAtlas(source: SquareGlyph())
        func pixel(_ x: Int, _ y: Int) -> Int { Int(atlas.pixels[y * atlas.columns * atlas.cellWidth + x]) }
        #expect(pixel(48, 60) > 128)
        #expect(pixel(1, 1) < 128)
        #expect(abs(pixel(24, 60) - 128) <= 12)
        #expect(abs(pixel(48, 30) - 128) <= 12)
    }

    @Test func neighboursDoNotBleed() {
        let atlas = Self.atlas
        let width = atlas.columns * atlas.cellWidth, height = atlas.rows * atlas.cellHeight
        #expect(atlas.pixels.count == width * height)
        var bleeding = 0
        for y in 0..<height {
            for x in 0..<width {
                let cx = x % atlas.cellWidth, cy = y % atlas.cellHeight
                let border = cx == 0 || cy == 0 || cx == atlas.cellWidth - 1 || cy == atlas.cellHeight - 1
                if border, atlas.pixels[y * width + x] >= 128 { bleeding += 1 }
            }
        }
        #expect(bleeding == 0)
    }
}
