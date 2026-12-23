import CoreGraphics
import Testing
import ZlyvaCore

struct RenderTests {
    @Test func snapshotRepeats() throws {
        let first = try snapshot(), again = try snapshot(), other = try snapshot(seed: 2)
        #expect(first.bytes == again.bytes)
        #expect(first.bytes != other.bytes)
    }

    @Test func rainIsVisibleOnBlack() throws {
        let pixels = try snapshot()
        #expect(pixels.meanLuminance > 0.005)
        #expect(pixels.luminances.max()! > 0.5)
    }

    @Test func amberIsWarm() throws {
        let sum = try snapshot(.amber).sum
        #expect(sum.x > sum.y && sum.y > sum.z)
    }

    @Test func coldIsCool() throws {
        let sum = try snapshot(.cold).sum
        #expect(sum.z > sum.x)
    }

    /// Portrait and ultra-wide displays must look as dark as a 16:9 one.
    @Test(arguments: [CGSize(width: 360, height: 640), CGSize(width: 1280, height: 360)])
    func depthIsAsDenseOnEveryShape(size: CGSize) throws {
        var settings = ZlyvaSettings()
        settings.mode = .depth
        func light(_ size: CGSize) throws -> Double {
            try (1...3).map { Pixels(try renderSnapshot(size: size, settings: settings, seed: $0, time: 20)).meanLuminance }.reduce(0, +) / 3
        }
        let ratio = try light(size) / light(CGSize(width: 640, height: 360))
        #expect((0.65...1.5).contains(ratio), "light ratio \(ratio)")
    }
}
