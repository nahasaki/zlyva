import AppKit
import Testing
import ZlyvaCore

@MainActor
struct RainViewTests {
    private func view() -> RainView {
        RainView(frame: NSRect(x: 0, y: 0, width: 320, height: 180), settings: ZlyvaSettings(), seed: 1)
    }

    @Test func startStopIsIdempotent() {
        let rain = view()
        #expect(!rain.isRunning)
        rain.start()
        rain.start()
        rain.start()
        #expect(rain.isRunning)
        rain.stop()
        #expect(!rain.isRunning)
        rain.stop()
        rain.start()
        #expect(rain.isRunning)
        rain.stop()
    }

    @Test func viewIsReleased() {
        weak var stopped: RainView?
        weak var running: RainView?
        autoreleasepool {
            let first = view(), second = view()
            first.start()
            first.stop()
            second.start()
            stopped = first
            running = second
        }
        #expect(stopped == nil)
        #expect(running == nil)
    }
}
