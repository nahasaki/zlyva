import CoreGraphics
import Foundation

/// One glyph to draw. The layout matches `Instance` in the shaders.
///
/// The world is centred on the view, y up. `z` is the distance from the camera,
/// and a plane at distance 1 fills the height of the view exactly.
public struct GlyphInstance: Equatable, Sendable {
    public var position: SIMD3<Float>
    public var width: Float
    public var glyph: UInt32
    public var brightness: Float
    /// 1 at the bright head, falling quickly to 0 behind it.
    public var head: Float
}

/// Runs the rain for one view and lists what to draw.
public struct RainEngine: Sendable {
    public var settings: ZlyvaSettings {
        didSet { if settings.glyphSize != oldValue.glyphSize { rebuild() } }
    }

    /// Seconds since the saver started. Decides the moment in the alternating mode.
    public var elapsed = 0.0

    /// Streams in the depth of a 16:9 view. Other shapes get their share.
    private static let depthStreams: Float = 260
    /// Glyphs in the depth are larger, so distant ones stay readable.
    private static let depthScale: Float = 1.6
    /// World height covered by the streams: the view height at the far end.
    private static let depthHeight: Float = 4

    private let seed: UInt64
    private let glyphCount: Int
    private var size: CGSize
    private var grid: RainGrid?
    private var flat: RainField?
    /// Where each flat column goes when the camera moves into the depth.
    private var flatDistances: [Float] = []
    private var depth: RainField?
    private var space: DepthSpace?

    public init(size: CGSize, settings: ZlyvaSettings, seed: UInt64, glyphCount: Int) {
        self.size = size
        self.settings = settings
        self.seed = seed
        self.glyphCount = glyphCount
        rebuild()
    }

    public mutating func resize(to newSize: CGSize) {
        guard newSize != size else { return }
        size = newSize
        rebuild()
    }

    private mutating func rebuild() {
        let newGrid = RainGrid(size: size, glyphSize: settings.glyphSize)
        guard newGrid != grid else { return }
        grid = newGrid
        guard let newGrid else {
            (flat, depth, space) = (nil, nil, nil)
            return
        }
        var random = SeededRandom(seed: seed)
        flat = RainField(streams: newGrid.columns, rows: newGrid.rows, glyphCount: glyphCount, seed: random.next())
        flatDistances = (0..<newGrid.columns).map { _ in .random(in: 0.4...3.5, using: &random) }
        let rows = Int((Self.depthHeight / (newGrid.cellHeight * Self.depthScale)).rounded(.up))
        let aspect = Float(newGrid.columns) * newGrid.cellWidth
        let streams = max(1, Int((Self.depthStreams * aspect / (16.0 / 9)).rounded()))
        depth = RainField(streams: streams, rows: rows, glyphCount: glyphCount, seed: random.next())
        space = DepthSpace(streams: streams, aspect: aspect, seed: random.next())
    }

    public mutating func advance(by seconds: Double) {
        flat?.advance(by: seconds, speed: settings.speed)
        depth?.advance(by: seconds, speed: settings.speed)
        space?.advance(by: seconds, speed: settings.speed)
    }

    public var instances: [GlyphInstance] {
        let blend = ModeClock.blend(mode: settings.mode, elapsed: elapsed)
        return flatInstances(blend) + depthInstances(blend)
    }

    private func flatInstances(_ blend: Float) -> [GlyphInstance] {
        let visibility = 1 - smoothstep(0.6, 1, blend)
        guard let grid, let flat, visibility > 0 else { return [] }
        let left = -Float(grid.columns) * grid.cellWidth / 2
        return flat.cells.compactMap { cell in
            let distance = 1 + (flatDistances[cell.stream] - 1) * blend
            let x = left + (Float(cell.stream) + 0.5) * grid.cellWidth
            let y = 0.5 - (Float(cell.row) + 0.5) * grid.cellHeight
            return GlyphInstance(cell, at: [x, y, distance], width: grid.cellWidth, visibility: visibility * DepthSpace.fade(distance: distance))
        }
    }

    private func depthInstances(_ blend: Float) -> [GlyphInstance] {
        let visibility = smoothstep(0, 0.7, blend)
        guard let grid, let depth, let space, visibility > 0 else { return [] }
        let height = grid.cellHeight * Self.depthScale
        return depth.cells.compactMap { cell in
            var position = space.position(of: cell.stream)
            position.y += Self.depthHeight / 2 - (Float(cell.row) + 0.5) * height
            return GlyphInstance(cell, at: position, width: grid.cellWidth * Self.depthScale, visibility: visibility * DepthSpace.fade(distance: position.z))
        }
    }
}

extension GlyphInstance {
    /// Returns nil for a glyph too dark to see.
    init?(_ cell: RainCell, at position: SIMD3<Float>, width: Float, visibility: Float) {
        guard visibility > 0.001 else { return nil }
        self.init(
            position: position, width: width, glyph: UInt32(cell.glyph), brightness: cell.brightness * visibility,
            // Brightness fades over about a second; its eighth power fades in about 0.14 s.
            head: cell.isHead ? 1 : pow(cell.brightness, 8)
        )
    }
}
