import Foundation
import Testing
@testable import ZlyvaSaver

@MainActor
struct HostLifecycleTests {
    private final class Record {
        var exits = 0
        var stopped: [String] = []
    }

    private let record = Record()
    private let first = NSObject(), second = NSObject()

    private func lifecycle() -> HostLifecycle {
        HostLifecycle(exit: { [record] in record.exits += 1 })
    }

    @Test func dismissalStopsViewsAndExitsOnce() {
        let host = lifecycle()
        host.started(ObjectIdentifier(first), isPreview: { false }) { [record] in record.stopped.append("first") }
        host.started(ObjectIdentifier(second), isPreview: { false }) { [record] in record.stopped.append("second") }
        host.screenSaverWillStop()
        host.screenSaverWillStop()
        #expect(record.stopped.sorted() == ["first", "second"])
        #expect(record.exits == 1)
        #expect(host.isIdle)
    }

    @Test func neverExitsWithPreview() {
        let host = lifecycle()
        host.started(ObjectIdentifier(first), isPreview: { true }) { [record] in record.stopped.append("preview") }
        host.started(ObjectIdentifier(second), isPreview: { false }) { [record] in record.stopped.append("full") }
        host.screenSaverWillStop()
        #expect(record.stopped == ["full"])
        #expect(record.exits == 0)
        #expect(!host.isIdle)
    }

    @Test func nothingToStopMeansNoExit() {
        let host = lifecycle()
        host.screenSaverWillStop()
        #expect(record.exits == 0)
    }

    @Test func worksAgainAfterRestart() {
        let host = lifecycle()
        for _ in 0..<2 {
            host.started(ObjectIdentifier(first), isPreview: { false }) {}
            #expect(!host.isIdle)
            host.screenSaverWillStop()
        }
        #expect(record.exits == 2)
    }

    @Test func stoppedViewIsForgotten() {
        let host = lifecycle()
        host.started(ObjectIdentifier(first), isPreview: { false }) { [record] in record.stopped.append("first") }
        host.stopped(ObjectIdentifier(first))
        #expect(host.isIdle)
        host.screenSaverWillStop()
        #expect(record.stopped.isEmpty)
    }
}
