import CoreGraphics
import Dispatch
import Metal

/// Draws glyph instances into a texture. Not safe to use from several threads at once.
public final class RainRenderer {
    public static let outputFormat = MTLPixelFormat.bgra8Unorm_srgb
    private static let sceneFormat = MTLPixelFormat.rgba16Float
    private static let framesInFlight = 3

    enum Failure: Error { case missingResource(String) }

    /// Matches `Uniforms` in the shaders.
    private struct Uniforms {
        var headColor: SIMD4<Float>
        var tailColor: SIMD4<Float>
        var aspect: Float
        var cellAspect = RainGrid.cellAspect
        var headIntensity: Float = 6
        var glow: Float
        var atlasCells: SIMD2<UInt32>
    }

    private let device: MTLDevice
    private let glyphPipeline: MTLRenderPipelineState
    private let shrinkPipeline: MTLRenderPipelineState
    private let growPipeline: MTLRenderPipelineState
    private let compositePipeline: MTLRenderPipelineState
    private let atlasTexture: MTLTexture
    private let atlasCells: SIMD2<UInt32>
    private let available = DispatchSemaphore(value: RainRenderer.framesInFlight)
    private var buffers = [MTLBuffer?](repeating: nil, count: RainRenderer.framesInFlight)
    private var frame = 0
    private var targets: Targets?

    /// Textures for one output size. `down[0]` is half the size of the scene,
    /// and each next level is half of the one before.
    private struct Targets {
        let scene: MTLTexture
        let down: [MTLTexture]
        let up: [MTLTexture]
    }

    public init(device: MTLDevice, atlas: GlyphAtlas) throws {
        self.device = device
        let library = try device.makeLibrary(source: Shaders.source, options: nil)

        func pipeline(_ vertex: String, _ fragment: String, _ format: MTLPixelFormat, additive: Bool = false) throws -> MTLRenderPipelineState {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: vertex)
            descriptor.fragmentFunction = library.makeFunction(name: fragment)
            let target = descriptor.colorAttachments[0]!
            target.pixelFormat = format
            target.isBlendingEnabled = additive
            target.destinationRGBBlendFactor = .one
            return try device.makeRenderPipelineState(descriptor: descriptor)
        }
        glyphPipeline = try pipeline("glyphVertex", "glyphFragment", Self.sceneFormat, additive: true)
        shrinkPipeline = try pipeline("screenVertex", "shrinkFragment", Self.sceneFormat)
        growPipeline = try pipeline("screenVertex", "growFragment", Self.sceneFormat)
        compositePipeline = try pipeline("screenVertex", "compositeFragment", Self.outputFormat)
        atlasCells = [UInt32(atlas.columns), UInt32(atlas.rows)]
        atlasTexture = try Self.upload(atlas, to: device)
    }

    private static func upload(_ atlas: GlyphAtlas, to device: MTLDevice) throws -> MTLTexture {
        let width = atlas.columns * atlas.cellWidth, height = atlas.rows * atlas.cellHeight
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: width, height: height, mipmapped: true)
        // Smaller levels would mix neighbouring glyphs.
        descriptor.mipmapLevelCount = 4
        guard let texture = device.makeTexture(descriptor: descriptor),
              let commands = device.makeCommandQueue()?.makeCommandBuffer(),
              let blit = commands.makeBlitCommandEncoder()
        else { throw Failure.missingResource("glyph atlas") }
        texture.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: atlas.pixels, bytesPerRow: width)
        blit.generateMipmaps(for: texture)
        blit.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        return texture
    }

    /// Waits if three frames are already queued on the GPU.
    public func encode(_ instances: [GlyphInstance], settings: ZlyvaSettings, into output: MTLTexture, commands: MTLCommandBuffer) {
        available.wait()
        commands.addCompletedHandler { [available] _ in available.signal() }
        frame = (frame + 1) % Self.framesInFlight

        guard let targets = targets(width: output.width, height: output.height) else { return }
        let scene = targets.scene
        let palette = Palette(settings.palette)
        var uniforms = Uniforms(
            headColor: SIMD4(palette.head, 1), tailColor: SIMD4(palette.tail, 1),
            aspect: Float(output.width) / Float(output.height), glow: Float(settings.glow), atlasCells: atlasCells
        )

        draw(into: scene, commands: commands) { encoder in
            guard let buffer = upload(instances) else { return }
            encoder.setRenderPipelineState(glyphPipeline)
            encoder.setVertexBuffer(buffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.setFragmentTexture(atlasTexture, index: 0)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: instances.count)
        }
        let bloom = encodeBloom(targets, glyphSize: settings.glyphSize, commands: commands)
        draw(into: output, commands: commands) { encoder in
            encoder.setRenderPipelineState(compositePipeline)
            encoder.setFragmentTexture(scene, index: 0)
            encoder.setFragmentTexture(bloom, index: 1)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }
    }

    /// Blurs the scene at many scales at once and mixes them into two layers.
    private func encodeBloom(_ targets: Targets, glyphSize: GlyphSize, commands: MTLCommandBuffer) -> MTLTexture {
        let scene = targets.scene
        var source = scene
        for level in targets.down {
            drawScreen(into: level, with: shrinkPipeline, textures: [source], commands: commands)
            source = level
        }
        let grid = RainGrid(size: CGSize(width: scene.width, height: scene.height), glyphSize: glyphSize)
        let cell = (grid?.cellWidth ?? 0.03) * Float(scene.height)
        let weights = Bloom.weights(levels: targets.down.count, cellPixels: cell)
        var glow = targets.down[targets.down.count - 1]
        var glowWeight = weights[weights.count - 1]
        for level in targets.up.indices.reversed() {
            var mix = SIMD2<Float>(weights[level], glowWeight)
            drawScreen(into: targets.up[level], with: growPipeline, textures: [targets.down[level], glow], commands: commands) {
                $0.setFragmentBytes(&mix, length: MemoryLayout<SIMD2<Float>>.stride, index: 0)
            }
            glow = targets.up[level]
            glowWeight = 1
        }
        return glow
    }

    private func drawScreen(
        into target: MTLTexture, with pipeline: MTLRenderPipelineState, textures: [MTLTexture],
        commands: MTLCommandBuffer, configure: (MTLRenderCommandEncoder) -> Void = { _ in }
    ) {
        draw(into: target, commands: commands) { encoder in
            encoder.setRenderPipelineState(pipeline)
            for (index, texture) in textures.enumerated() { encoder.setFragmentTexture(texture, index: index) }
            configure(encoder)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }
    }

    private func draw(into target: MTLTexture, commands: MTLCommandBuffer, _ body: (MTLRenderCommandEncoder) -> Void) {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        body(encoder)
        encoder.endEncoding()
    }

    private func upload(_ instances: [GlyphInstance]) -> MTLBuffer? {
        guard !instances.isEmpty else { return nil }
        let length = instances.count * MemoryLayout<GlyphInstance>.stride
        if (buffers[frame]?.length ?? 0) < length {
            buffers[frame] = device.makeBuffer(length: length * 3 / 2, options: .storageModeShared)
        }
        guard let buffer = buffers[frame] else { return nil }
        instances.withUnsafeBytes { buffer.contents().copyMemory(from: $0.baseAddress!, byteCount: length) }
        return buffer
    }

    private func targets(width: Int, height: Int) -> Targets? {
        if let targets, targets.scene.width == width, targets.scene.height == height { return targets }
        func texture(_ level: Int) -> MTLTexture? {
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: Self.sceneFormat, width: max(1, width >> level), height: max(1, height >> level), mipmapped: false
            )
            descriptor.usage = [.renderTarget, .shaderRead]
            descriptor.storageMode = .private
            return device.makeTexture(descriptor: descriptor)
        }
        let levels = Bloom.levels(height: height)
        let down = (1...levels).compactMap(texture), up = (1..<levels).compactMap(texture)
        guard let scene = texture(0), down.count == levels, up.count == levels - 1 else { return nil }
        targets = Targets(scene: scene, down: down, up: up)
        return targets
    }
}
