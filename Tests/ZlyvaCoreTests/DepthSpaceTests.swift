import CoreGraphics
import Testing
import ZlyvaCore

struct DepthSpaceTests {
    private let step = 1.0 / 60

    @Test func streamsRecycleUnseen() {
        var space = DepthSpace(streams: 260, aspect: 16.0 / 9, seed: 1)
        var before = (0..<260).map { space.position(of: $0).z }
        var recycled = Set<Int>()
        var outside = 0, visibleJumps = 0
        for _ in 0..<7200 {
            space.advance(by: step, speed: 1)
            for stream in 0..<260 {
                let distance = space.position(of: stream).z
                if !(0.3...4).contains(distance) { outside += 1 }
                if distance > before[stream] {
                    recycled.insert(stream)
                    if DepthSpace.fade(distance: before[stream]) > 0.001 || DepthSpace.fade(distance: distance) > 0.001 { visibleJumps += 1 }
                }
                before[stream] = distance
            }
        }
        #expect(outside == 0)
        #expect(visibleJumps == 0)
        #expect(recycled.count == 260)
    }

    @Test func hugeStepIsClamped() {
        var woken = DepthSpace(streams: 10, aspect: 1.6, seed: 1), normal = woken
        woken.advance(by: 3600, speed: 1)
        normal.advance(by: 0.1, speed: 1)
        #expect((0..<10).map(woken.position) == (0..<10).map(normal.position))
    }

    @Test(arguments: [(0.3, 0.0), (0.35, 0), (0.7, 1), (1, 1), (2.5, 1), (4, 0)])
    func fadeCurve(distance: Float, expected: Float) {
        #expect(abs(DepthSpace.fade(distance: distance) - expected) < 0.0001)
    }
}

struct DepthEngineTests {
    private func engine(_ mode: RainMode, elapsed: Double = 0) -> RainEngine {
        var settings = ZlyvaSettings()
        settings.mode = mode
        var engine = RainEngine(size: CGSize(width: 1920, height: 1080), settings: settings, seed: 1, glyphCount: 64)
        engine.elapsed = elapsed
        return engine
    }

    @Test func blendZeroIsFlat() {
        #expect(engine(.alternating, elapsed: 100).instances == engine(.flat).instances)
    }

    @Test func depthUsesManyDistances() {
        let distances = engine(.depth).instances.map(\.position.z)
        #expect(distances.min()! < 0.8 && distances.max()! > 3)
    }

    @Test func transitionIsSmooth() {
        var rain = engine(.alternating, elapsed: 239)
        func light() -> Float { rain.instances.reduce(0) { $0 + $1.brightness } }
        var before = light(), largest: Float = 0
        for frame in 1...600 {
            rain.elapsed = 239 + Double(frame) / 60
            rain.advance(by: 1.0 / 60)
            let now = light()
            largest = max(largest, abs(now - before) / before)
            before = now
        }
        #expect(largest < 0.05, "largest change \(largest)")
    }
}
