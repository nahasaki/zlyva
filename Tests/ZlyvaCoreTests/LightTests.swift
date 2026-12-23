import CoreGraphics
import Testing
@testable import ZlyvaCore

private struct SolidGlyph: GlyphSource {
    let count = 1
    func outline(at index: Int) -> CGPath {
        CGPath(rect: CGRect(x: 0.05, y: 0.05, width: 0.9, height: 0.9), transform: nil)
    }
}

struct LightTests {
    private func litPixels(_ pixels: Pixels) -> Int { pixels.luminances.filter { $0 > 0.02 }.count }

    @Test func glowSpreads() throws {
        #expect(litPixels(try snapshot(glow: 1)) >= 2 * litPixels(try snapshot(glow: 0)))
    }

    @Test func glowZeroIsClean() throws {
        let size = CGSize(width: 640, height: 360)
        var settings = ZlyvaSettings()
        settings.mode = .flat
        settings.glow = 0
        var engine = RainEngine(size: size, settings: settings, seed: 1, glyphCount: 64)
        for _ in 0..<600 { engine.advance(by: 1.0 / 60) }
        let pixels = try snapshot(glow: 0)
        let cell = Double(engine.instances[0].width) * 360

        // Mark everything within three cells of a glyph, then look at the rest.
        var near = [Bool](repeating: false, count: 640 * 360)
        for glyph in engine.instances {
            let x = Double(glyph.position.x) * 360 + 320, y = 180 - Double(glyph.position.y) * 360
            for row in max(0, Int(y - 3 * cell))..<max(0, min(360, Int(y + 3 * cell))) {
                for column in max(0, Int(x - 3 * cell))..<max(0, min(640, Int(x + 3 * cell))) { near[row * 640 + column] = true }
            }
        }
        let far = pixels.luminances.enumerated().filter { !near[$0.offset] }.map(\.element)
        #expect(!far.isEmpty)
        #expect(far.allSatisfy { $0 < 0.01 } == true)
    }

    @Test(arguments: PaletteChoice.allCases)
    func notHarsh(palette: PaletteChoice) throws {
        let mean = try snapshot(palette, glow: 1.5).meanLuminance
        #expect(mean < 0.15, "mean luminance \(mean)")
    }

    @Test func headsKeepColour() throws {
        let pixels = try snapshot(.amber)
        let white = stride(from: 0, to: pixels.bytes.count, by: 4).filter { pixels.bytes[$0..<$0 + 3].min()! == 255 }.count
        #expect(Double(white) / Double(640 * 360) <= 0.005)
    }

    @Test func cornersAreDarker() throws {
        var settings = ZlyvaSettings()
        settings.glow = 0
        let field = GlyphInstance(position: [0, 0, 1], width: 6, glyph: 0, brightness: 0.5, head: 0)
        let image = try renderImage([field], size: CGSize(width: 640, height: 360), settings: settings, atlas: GlyphAtlas(source: SolidGlyph()))
        let pixels = Pixels(image)
        func around(_ x: Int, _ y: Int) -> Double {
            var sum = 0.0
            for dy in -4...4 { for dx in -4...4 { sum += pixels.luminance(x + dx, y + dy) } }
            return sum / 81
        }
        let centre = around(320, 180)
        #expect(centre > 0.1)
        for (x, y) in [(24, 14), (615, 14), (24, 345), (615, 345)] {
            #expect((0.6...0.9).contains(around(x, y) / centre), "corner \(around(x, y) / centre)")
        }
    }
}
