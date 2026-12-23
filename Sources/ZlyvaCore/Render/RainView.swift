import AppKit
import Metal
import QuartzCore
import os

/// Shows the rain. It draws only between `start()` and `stop()`.
@MainActor
public final class RainView: NSView {
    private static let log = Logger(subsystem: "local.zlyva.saver", category: "render")

    public var settings: ZlyvaSettings {
        didSet { engine.settings = settings }
    }
    public private(set) var isRunning = false
    /// Starts the alternating mode partway through its cycle, for previews.
    public var clockOffset = 0.0

    private let metalLayer = CAMetalLayer()
    private var engine: RainEngine
    private var renderer: RainRenderer?
    private var queue: MTLCommandQueue?
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval?
    private var frames = 0

    /// The display link keeps its target alive, so it must not be the view itself.
    private final class Target: NSObject {
        weak var view: RainView?
        @MainActor @objc func tick(_ link: CADisplayLink) { view?.drawFrame(at: link.targetTimestamp) }
    }

    public init(frame: NSRect, settings: ZlyvaSettings, seed: UInt64) {
        self.settings = settings
        engine = RainEngine(size: frame.size, settings: settings, seed: seed, glyphCount: GlyphAtlas.standard.count)
        super.init(frame: frame)
        metalLayer.pixelFormat = RainRenderer.outputFormat
        metalLayer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        metalLayer.wantsExtendedDynamicRangeContent = false
        metalLayer.isOpaque = true
        metalLayer.backgroundColor = CGColor(gray: 0, alpha: 1)
        layer = metalLayer
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    isolated deinit { stop() }

    public func start() {
        guard !isRunning else { return }
        do {
            guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
                throw RainRenderer.Failure.missingResource("Metal device")
            }
            renderer = try RainRenderer(device: device, atlas: .standard)
            metalLayer.device = device
            self.queue = queue
        } catch {
            Self.log.error("Cannot draw, staying black: \(String(describing: error), privacy: .public)")
            return
        }
        isRunning = true
        SharedClock.shared.join()
        lastFrame = nil
        let target = Target()
        target.view = self
        link = displayLink(target: target, selector: #selector(Target.tick))
        link?.add(to: .main, forMode: .common)
    }

    public func stop() {
        guard isRunning else { return }
        isRunning = false
        SharedClock.shared.leave()
        link?.invalidate()
        link = nil
        renderer = nil
        queue = nil
    }

    private func drawFrame(at time: CFTimeInterval) {
        engine.advance(by: time - (lastFrame ?? time))
        lastFrame = time
        engine.elapsed = SharedClock.shared.elapsed + clockOffset
        let scale = window?.backingScaleFactor ?? 1
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        engine.resize(to: size)
        guard size.width >= 1, size.height >= 1 else { return }
        if metalLayer.drawableSize != size { metalLayer.drawableSize = size }
        guard let renderer, let commands = queue?.makeCommandBuffer(), let drawable = metalLayer.nextDrawable() else { return }
        renderer.encode(engine.instances, settings: settings, into: drawable.texture, commands: commands)
        commands.present(drawable)
        commands.commit()
        frames += 1
        if frames % 600 == 0 {
            Self.log.info("pid=\(ProcessInfo.processInfo.processIdentifier) frames=\(self.frames) screen=\(self.window?.screen?.localizedName ?? "none", privacy: .public)")
        }
    }
}
