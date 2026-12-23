import CoreGraphics

/// Supplies glyph shapes. A font could stand behind this just as well.
public protocol GlyphSource: Sendable {
    var count: Int { get }

    /// A filled outline (non-zero winding) inside the unit square, y up.
    /// The unit square is later stretched to the 1:1.25 shape of a rain cell.
    func outline(at index: Int) -> CGPath
}
