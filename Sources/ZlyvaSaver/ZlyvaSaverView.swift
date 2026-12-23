import AppKit
import ScreenSaver
import ZlyvaCore
import os

/// The screen saver that macOS loads. It shows a `RainView` and passes on the saved options.
@objc(ZlyvaSaverView)
public final class ZlyvaSaverView: ScreenSaverView {
    private static let log = Logger(subsystem: "local.zlyva.saver", category: "host")

    private var rain: RainView?
    private var optionsWindow: NSWindow?

    var isRaining: Bool { rain?.isRunning ?? false }

    /// `isPreview` is reported to be unreliable, while the preview in System
    /// Settings is always far smaller than any display.
    private var isSmallPreview: Bool { bounds.width < 640 }

    private static var store: UserDefaults {
        ScreenSaverDefaults(forModuleWithName: "local.zlyva.saver") ?? .standard
    }

    public override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        wantsLayer = true
        layer?.backgroundColor = CGColor(gray: 0, alpha: 1)
        note("init isPreview=\(isPreview) frame=\(NSStringFromRect(frame))")
    }

    required init?(coder: NSCoder) { nil }

    public override func startAnimation() {
        super.startAnimation()
        guard rain == nil else { return }
        let rain = RainView(frame: bounds, settings: ZlyvaSettings(from: Self.store), seed: newSeed())
        rain.autoresizingMask = [.width, .height]
        addSubview(rain)
        rain.start()
        self.rain = rain
        HostLifecycle.shared.started(ObjectIdentifier(self), isPreview: isSmallPreview) { [weak self] in self?.stopRain() }
        note("start preview=\(isSmallPreview) screen=\(window?.screen?.localizedName ?? "none")")
    }

    public override func stopAnimation() {
        super.stopAnimation()
        stopRain()
    }

    private func stopRain() {
        guard let rain else { return }
        rain.stop()
        rain.removeFromSuperview()
        self.rain = nil
        HostLifecycle.shared.stopped(ObjectIdentifier(self))
        note("stop")
    }

    /// Different on each display and on each start.
    private func newSeed() -> UInt64 {
        let display = window?.screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32 ?? 0
        var random = SeededRandom(seed: UInt64(display) << 32 ^ Date.now.timeIntervalSinceReferenceDate.bitPattern)
        return random.next()
    }

    public override var hasConfigureSheet: Bool { true }

    public override var configureSheet: NSWindow? {
        let window = OptionsSheet.window(store: Self.store)
        optionsWindow = window
        return window
    }

    private func note(_ text: String) {
        let id = String(UInt(bitPattern: ObjectIdentifier(self)), radix: 16)
        Self.log.notice("pid=\(ProcessInfo.processInfo.processIdentifier) view=\(id, privacy: .public) \(text, privacy: .public)")
    }
}
