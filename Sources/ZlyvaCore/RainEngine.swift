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

    private let seed: UInt64
    private let glyphCount: Int
    private var size: CGSize
    private var grid: RainGrid?
    private var flat: RainField?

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
        flat = newGrid.map { RainField(streams: $0.columns, rows: $0.rows, glyphCount: glyphCount, seed: seed) }
    }

    public mutating func advance(by seconds: Double) {
        flat?.advance(by: seconds, speed: settings.speed)
    }

    public var instances: [GlyphInstance] {
        guard let grid, let flat else { return [] }
        let left = -Float(grid.columns) * grid.cellWidth / 2
        return flat.cells.map { cell in
            let x = left + (Float(cell.stream) + 0.5) * grid.cellWidth
            let y = 0.5 - (Float(cell.row) + 0.5) * grid.cellHeight
            return GlyphInstance(cell, at: [x, y, 1], width: grid.cellWidth)
        }
    }
}

extension GlyphInstance {
    init(_ cell: RainCell, at position: SIMD3<Float>, width: Float) {
        self.init(
            position: position, width: width, glyph: UInt32(cell.glyph), brightness: cell.brightness,
            // Brightness fades over about a second; its eighth power fades in about 0.14 s.
            head: cell.isHead ? 1 : pow(cell.brightness, 8)
        )
    }
}
