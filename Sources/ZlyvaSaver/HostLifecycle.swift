import AppKit

/// Stops the rain when the system ends the screen saver.
///
/// macOS does not reliably call `stopAnimation`, and its host process stays
/// alive with old views inside. So full-screen views are stopped here, and the
/// host is asked to exit, unless a preview in System Settings is still running.
@MainActor
final class HostLifecycle {
    static let shared: HostLifecycle = {
        let lifecycle = HostLifecycle {
            // Leave time for a quick restart, which would reuse this process.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                if HostLifecycle.shared.isIdle { exit(0) }
            }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: .init("com.apple.screensaver.willstop"), object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { HostLifecycle.shared.screenSaverWillStop() }
        }
        return lifecycle
    }()

    private struct Entry {
        let isPreview: () -> Bool
        let stop: () -> Void
    }

    private let exitHost: () -> Void
    private var running: [ObjectIdentifier: Entry] = [:]

    init(exit: @escaping () -> Void) {
        exitHost = exit
    }

    var isIdle: Bool { running.isEmpty }

    /// `isPreview` is asked at the end, because a view may get its real size after it starts.
    func started(_ id: ObjectIdentifier, isPreview: @escaping () -> Bool, stop: @escaping () -> Void) {
        running[id] = Entry(isPreview: isPreview, stop: stop)
    }

    func stopped(_ id: ObjectIdentifier) {
        running[id] = nil
    }

    func screenSaverWillStop() {
        let fullScreen = running.filter { !$0.value.isPreview() }
        guard !fullScreen.isEmpty else { return }
        for (id, entry) in fullScreen {
            running[id] = nil
            entry.stop()
        }
        if running.isEmpty { exitHost() }
    }
}
