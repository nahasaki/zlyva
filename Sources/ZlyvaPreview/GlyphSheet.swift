import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import ZlyvaCore

/// Every glyph large, then again at the size it has in the rain on a 5K display.
func glyphSheet() -> CGImage {
    let glyphs = HandDrawnGlyphs()
    let large = CGSize(width: 96, height: 120), small = CGSize(width: 23, height: 29)
    let columns = 16
    let size = CGSize(width: 1640, height: 780)
    let context = CGContext(
        data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.setFillColor(CGColor(gray: 0, alpha: 1))
    context.fill(CGRect(origin: .zero, size: size))
    context.setFillColor(CGColor(srgbRed: 1, green: 0.72, blue: 0.3, alpha: 1))

    func draw(_ index: Int, at origin: CGPoint, size cell: CGSize) {
        context.saveGState()
        context.translateBy(x: origin.x, y: size.height - origin.y - cell.height)
        context.scaleBy(x: cell.width, y: cell.height)
        context.addPath(glyphs.outline(at: index))
        context.fillPath()
        context.restoreGState()
    }

    for index in 0..<glyphs.count {
        let column = CGFloat(index % columns), row = CGFloat(index / columns)
        draw(index, at: CGPoint(x: 20 + column * 100, y: 20 + row * 140), size: large)
        draw(index, at: CGPoint(x: 20 + CGFloat(index) * 25, y: 640), size: small)
    }
    return context.makeImage()!
}

func writePNG(_ image: CGImage, to path: String) throws {
    let url = URL(fileURLWithPath: path)
    guard let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw CocoaError(.fileWriteUnknown)
    }
    CGImageDestinationAddImage(file, image, nil)
    guard CGImageDestinationFinalize(file) else { throw CocoaError(.fileWriteUnknown) }
}
