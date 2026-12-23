import CoreGraphics
import Testing
import ZlyvaCore

struct RainEngineTests {
    private let size = CGSize(width: 640, height: 360)

    private func flatSettings() -> ZlyvaSettings {
        var settings = ZlyvaSettings()
        settings.mode = .flat
        return settings
    }

    @Test func flatFillsView() throws {
        let engine = RainEngine(size: size, settings: flatSettings(), seed: 1, glyphCount: 64)
        let grid = try #require(RainGrid(size: size, glyphSize: .medium))
        let instances = engine.instances
        #expect(!instances.isEmpty)
        let halfWidth = Float(size.width / size.height) / 2
        let outside = instances.filter {
            $0.position.z != 1 || abs($0.position.x) > halfWidth || abs($0.position.y) > 0.5 + grid.cellHeight
        }
        #expect(outside.isEmpty)
        let xs = instances.map(\.position.x)
        #expect(xs.min()! < -halfWidth * 0.8 && xs.max()! > halfWidth * 0.8)
    }

    @Test func emptyViewIsSafe() {
        var engine = RainEngine(size: .zero, settings: flatSettings(), seed: 1, glyphCount: 64)
        engine.advance(by: 1.0 / 60)
        #expect(engine.instances.isEmpty)
        engine.resize(to: size)
        #expect(!engine.instances.isEmpty)
        engine.resize(to: .zero)
        #expect(engine.instances.isEmpty)
    }

    @Test func glyphSizeChangesTheRain() {
        var engine = RainEngine(size: size, settings: flatSettings(), seed: 1, glyphCount: 64)
        let before = engine.instances[0].width
        engine.settings.glyphSize = .large
        #expect(engine.instances[0].width > before)
    }
}
