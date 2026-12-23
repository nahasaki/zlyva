import CoreGraphics
import Foundation
import Metal

/// Renders the rain as it looks after `time` seconds. The same input gives the same image.
public func renderSnapshot(size: CGSize, settings: ZlyvaSettings, seed: UInt64, time: Double) throws -> CGImage {
    let atlas = GlyphAtlas.standard
    var engine = RainEngine(size: size, settings: settings, seed: seed, glyphCount: atlas.count)
    for _ in 0..<Int(time * 60) { engine.advance(by: 1.0 / 60) }
    engine.elapsed = time
    return try renderImage(engine.instances, size: size, settings: settings, atlas: atlas)
}

func renderImage(_ instances: [GlyphInstance], size: CGSize, settings: ZlyvaSettings, atlas: GlyphAtlas) throws -> CGImage {
    guard let device = MTLCreateSystemDefaultDevice() else { throw RainRenderer.Failure.missingResource("Metal device") }
    let renderer = try RainRenderer(device: device, atlas: atlas)
    let width = Int(size.width), height = Int(size.height), stride = width * 4
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: RainRenderer.outputFormat, width: width, height: height, mipmapped: false)
    descriptor.usage = .renderTarget
    descriptor.storageMode = .shared
    guard let output = device.makeTexture(descriptor: descriptor), let commands = device.makeCommandQueue()?.makeCommandBuffer() else {
        throw RainRenderer.Failure.missingResource("snapshot texture")
    }
    renderer.encode(instances, settings: settings, into: output, commands: commands)
    commands.commit()
    commands.waitUntilCompleted()
    if let error = commands.error { throw error }

    var pixels = Data(count: stride * height)
    pixels.withUnsafeMutableBytes {
        output.getBytes($0.baseAddress!, bytesPerRow: stride, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
    }
    let layout = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
    guard let provider = CGDataProvider(data: pixels as CFData), let image = CGImage(
        width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: stride,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: layout),
        provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
    ) else { throw RainRenderer.Failure.missingResource("snapshot image") }
    return image
}
