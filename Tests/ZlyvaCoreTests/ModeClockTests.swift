import Testing
@testable import ZlyvaCore

struct ModeClockTests {
    @Test(arguments: [(0.0, 0.0), (239, 0), (244, 0.5), (248, 1), (487, 1), (492, 0.5), (496, 0), (740, 0.5)])
    func alternatingCycle(elapsed: Double, expected: Double) {
        #expect(abs(Double(ModeClock.blend(mode: .alternating, elapsed: elapsed)) - expected) < 0.01)
    }

    @Test(arguments: [0.0, 100, 244, 300])
    func fixedModesNeverChange(elapsed: Double) {
        #expect(ModeClock.blend(mode: .flat, elapsed: elapsed) == 0)
        #expect(ModeClock.blend(mode: .depth, elapsed: elapsed) == 1)
    }

    @Test @MainActor func clockRestartsWithTheFirstView() {
        var now = 100.0
        let clock = SharedClock(now: { now })
        #expect(clock.elapsed == 0)
        clock.join()
        now = 110
        clock.join()
        #expect(clock.elapsed == 10)
        clock.leave()
        now = 120
        #expect(clock.elapsed == 20)
        clock.leave()
        now = 500
        clock.join()
        #expect(clock.elapsed == 0)
    }
}
