import AppKit
import Metal
import QuartzCore
import ScreenSaver
import ZlyvaCore
import os

private let log = Logger(subsystem: "local.zlyva.saver", category: "host")
private let moduleName = "local.zlyva.saver"

/// Minimal saver that records how the system host treats third-party savers.
@objc(ZlyvaSaverView)
public final class ZlyvaSaverView: ScreenSaverView {
    private let metalLayer = CAMetalLayer()
    private var queue: MTLCommandQueue?
    private var link: CADisplayLink?
    private var frames = 0
    private var observers: [NSObjectProtocol] = []
    private lazy var id = String(UInt(bitPattern: ObjectIdentifier(self)), radix: 16)

    public override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        let device = MTLCreateSystemDefaultDevice()
        queue = device?.makeCommandQueue()
        metalLayer.device = device
        metalLayer.pixelFormat = .bgra8Unorm_srgb
        wantsLayer = true
        layer = metalLayer
        let counter = Self.defaults?.integer(forKey: "counter") ?? -1
        note("init preview=\(isPreview) frame=\(NSStringFromRect(frame)) counter=\(counter) metal=\(queue != nil)")
        for name in ["com.apple.screensaver.willstop", "com.apple.screensaver.didstop"] {
            observers.append(DistributedNotificationCenter.default().addObserver(
                forName: .init(name), object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.note("notification \(name)") }
            })
        }
    }

    required init?(coder: NSCoder) { nil }

    isolated deinit {
        observers.forEach(DistributedNotificationCenter.default().removeObserver)
        note("deinit")
    }

    private static var defaults: ScreenSaverDefaults? {
        ScreenSaverDefaults(forModuleWithName: moduleName)
    }

    private func note(_ text: String) {
        log.notice("pid=\(ProcessInfo.processInfo.processIdentifier) view=\(self.id, privacy: .public) \(text, privacy: .public)")
    }

    public override func startAnimation() {
        super.startAnimation()
        note("startAnimation screen=\(window?.screen?.localizedName ?? "none") window=\(window != nil)")
        link?.invalidate()
        link = displayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
    }

    public override func stopAnimation() {
        super.stopAnimation()
        note("stopAnimation frames=\(frames)")
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        frames += 1
        if frames % 60 == 0 { note("frames=\(frames) screen=\(window?.screen?.localizedName ?? "none")") }
        let scale = window?.backingScaleFactor ?? 2
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        guard size.width >= 1, size.height >= 1 else { return }
        if metalLayer.drawableSize != size { metalLayer.drawableSize = size }
        guard let drawable = metalLayer.nextDrawable(), let commands = queue?.makeCommandBuffer() else { return }
        let glow = 0.10 + 0.04 * sin(link.timestamp * 0.8)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: glow, green: glow * 0.5, blue: glow * 0.08, alpha: 1)
        commands.makeRenderCommandEncoder(descriptor: pass)?.endEncoding()
        commands.present(drawable)
        commands.commit()
    }

    public override var hasConfigureSheet: Bool { true }

    public override var configureSheet: NSWindow? {
        let sheet = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 260, height: 90), styleMask: [.titled], backing: .buffered, defer: false)
        let button = NSButton(title: "Count and close", target: self, action: #selector(countAndClose))
        button.frame = NSRect(x: 50, y: 30, width: 160, height: 30)
        sheet.contentView?.addSubview(button)
        return sheet
    }

    @objc private func countAndClose(_ sender: NSButton) {
        if let defaults = Self.defaults {
            defaults.set(defaults.integer(forKey: "counter") + 1, forKey: "counter")
            note("saved counter=\(defaults.integer(forKey: "counter")) ok=\(defaults.synchronize())")
        }
        guard let sheet = sender.window else { return }
        sheet.sheetParent?.endSheet(sheet) ?? sheet.close()
    }
}
