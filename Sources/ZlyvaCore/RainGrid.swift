import CoreGraphics

/// Cell layout for a view. One world unit is the height of the view.
public struct RainGrid: Equatable, Sendable {
    static let cellAspect: Float = 1.25

    public let columns: Int
    public let rows: Int
    public let cellWidth: Float
    public let cellHeight: Float

    /// Returns nil when the view has no usable area.
    public init?(size: CGSize, glyphSize: GlyphSize) {
        guard size.width.isFinite, size.height.isFinite, size.width >= 1, size.height >= 1 else { return nil }
        let aspect = Double(size.width / size.height)
        columns = max(4, Int((glyphSize.referenceColumns * aspect / (16.0 / 9.0)).rounded()))
        cellWidth = Float(aspect) / Float(columns)
        cellHeight = cellWidth * Self.cellAspect
        rows = Int((1 / cellHeight).rounded(.up))
    }
}
