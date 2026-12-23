import CoreGraphics
import Testing
import ZlyvaCore

struct RainGridTests {
    @Test(arguments: [
        (CGSize(width: 5120, height: 2880), 55),
        (CGSize(width: 3456, height: 2234), 48),
        (CGSize(width: 2880, height: 5120), 17),
    ])
    func columnsFollowShape(size: CGSize, columns: Int) {
        #expect(RainGrid(size: size, glyphSize: .medium)?.columns == columns)
    }

    @Test func sizesGiveMoreOrFewerColumns() {
        let size = CGSize(width: 1920, height: 1080)
        #expect(RainGrid(size: size, glyphSize: .small)?.columns == 75)
        #expect(RainGrid(size: size, glyphSize: .large)?.columns == 40)
    }

    @Test(arguments: [CGSize.zero, CGSize(width: 0, height: 100), CGSize(width: 100, height: -1), CGSize(width: CGFloat.nan, height: 100)])
    func unusableSizeGivesNothing(size: CGSize) {
        #expect(RainGrid(size: size, glyphSize: .medium) == nil)
    }

    @Test(arguments: [
        CGSize(width: 5120, height: 2880), CGSize(width: 3456, height: 2234),
        CGSize(width: 2880, height: 5120), CGSize(width: 5120, height: 1440),
    ])
    func everyShapeIsFilled(size: CGSize) throws {
        let grid = try #require(RainGrid(size: size, glyphSize: .medium))
        #expect(abs(grid.cellHeight / grid.cellWidth - 1.25) < 0.001)
        #expect(abs(Float(grid.columns) * grid.cellWidth - Float(size.width / size.height)) < 0.001)
        #expect(Float(grid.rows) * grid.cellHeight >= 1)
    }
}
