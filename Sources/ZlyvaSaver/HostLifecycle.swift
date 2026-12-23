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

    private let exitHost: () -> Void
    private var fullScreen: [ObjectIdentifier: () -> Void] = [:]
    private var previews: Set<ObjectIdentifier> = []

    init(exit: @escaping () -> Void) {
        exitHost = exit
    }

    var isIdle: Bool { fullScreen.isEmpty && previews.isEmpty }

    func started(_ id: ObjectIdentifier, isPreview: Bool, stop: @escaping () -> Void) {
        if isPreview {
            previews.insert(id)
        } else {
            fullScreen[id] = stop
        }
    }

    func stopped(_ id: ObjectIdentifier) {
        fullScreen[id] = nil
        previews.remove(id)
    }

    func screenSaverWillStop() {
        guard !fullScreen.isEmpty else { return }
        let stops = fullScreen.values
        fullScreen = [:]
        stops.forEach { $0() }
        if previews.isEmpty { exitHost() }
    }
}
