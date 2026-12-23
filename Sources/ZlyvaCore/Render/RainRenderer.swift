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
    private let compositePipeline: MTLRenderPipelineState
    private let atlasTexture: MTLTexture
    private let atlasCells: SIMD2<UInt32>
    private let available = DispatchSemaphore(value: RainRenderer.framesInFlight)
    private var buffers = [MTLBuffer?](repeating: nil, count: RainRenderer.framesInFlight)
    private var frame = 0
    private var scene: MTLTexture?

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

        guard let scene = sceneTexture(width: output.width, height: output.height) else { return }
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
        draw(into: output, commands: commands) { encoder in
            encoder.setRenderPipelineState(compositePipeline)
            encoder.setFragmentTexture(scene, index: 0)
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

    private func sceneTexture(width: Int, height: Int) -> MTLTexture? {
        if let scene, scene.width == width, scene.height == height { return scene }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Self.sceneFormat, width: width, height: height, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .private
        scene = device.makeTexture(descriptor: descriptor)
        return scene
    }
}
