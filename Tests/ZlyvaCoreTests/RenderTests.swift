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
}
