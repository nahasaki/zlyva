import CoreGraphics
import Foundation
import ZlyvaCore

/// Reads an image as linear light, for measuring renders.
struct Pixels {
    let width: Int
    let height: Int
    let bytes: [UInt8]

    init(_ image: CGImage) {
        width = image.width
        height = image.height
        var data = [UInt8](repeating: 0, count: width * height * 4)
        data.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )!
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        bytes = data
    }

    private static let linear: [Double] = (0...255).map {
        let value = Double($0) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    func color(_ x: Int, _ y: Int) -> SIMD3<Double> {
        let at = (y * width + x) * 4
        return SIMD3(Self.linear[Int(bytes[at])], Self.linear[Int(bytes[at + 1])], Self.linear[Int(bytes[at + 2])])
    }

    func luminance(_ x: Int, _ y: Int) -> Double {
        let c = color(x, y)
        return 0.2126 * c.x + 0.7152 * c.y + 0.0722 * c.z
    }

    var luminances: [Double] {
        (0..<width * height).map { luminance($0 % width, $0 / width) }
    }

    var sum: SIMD3<Double> {
        (0..<width * height).reduce(into: SIMD3()) { $0 += color($1 % width, $1 / width) }
    }

    var meanLuminance: Double { luminances.reduce(0, +) / Double(width * height) }
}

func snapshot(
    _ palette: PaletteChoice = .amberCold, glow: Double = 1, mode: RainMode = .flat, seed: UInt64 = 1, time: Double = 10
) throws -> Pixels {
    var settings = ZlyvaSettings()
    settings.palette = palette
    settings.glow = glow
    settings.mode = mode
    return Pixels(try renderSnapshot(size: CGSize(width: 640, height: 360), settings: settings, seed: seed, time: time))
}
