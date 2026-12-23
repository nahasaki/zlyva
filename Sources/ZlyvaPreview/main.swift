import CoreGraphics
import Foundation
import ZlyvaCore

let usage = """
    Usage: ZlyvaPreview [options]
      (no command)            window with live controls
      --fullscreen            every display, Esc quits
      --start-at 235          skip ahead in the alternating mode
      --snapshot out.png      one frame; also --time 10 --seed 1 --size 2560x1440
      --glyph-sheet out.png   every glyph
      --bench                 GPU time at both display sizes; also --frames 300
    Options: --palette amber|cold|amberCold  --mode flat|depth|alternating
             --glyph-size small|medium|large  --speed 0.5...1.5  --glow 0...1.5
    """

struct UsageError: Error { let text: String }

let arguments = Array(CommandLine.arguments.dropFirst())

/// The value after a `--name` option.
func option(_ name: String) throws -> String? {
    guard let index = arguments.firstIndex(of: name) else { return nil }
    guard index + 1 < arguments.count else { throw UsageError(text: "\(name) needs a value") }
    return arguments[index + 1]
}

func option<T>(_ name: String, _ parse: (String) -> T?) throws -> T? {
    guard let text = try option(name) else { return nil }
    guard let value = parse(text) else { throw UsageError(text: "Cannot use \(text) for \(name)") }
    return value
}

func parseSize(_ text: String) -> CGSize? {
    let parts = text.split(separator: "x").compactMap { Int($0) }
    guard parts.count == 2, parts.allSatisfy({ (1...16384).contains($0) }) else { return nil }
    return CGSize(width: parts[0], height: parts[1])
}

@MainActor func run() throws {
    var settings = ZlyvaSettings()
    settings.palette = try option("--palette", PaletteChoice.init(rawValue:)) ?? settings.palette
    settings.mode = try option("--mode", RainMode.init(rawValue:)) ?? settings.mode
    settings.glyphSize = try option("--glyph-size", GlyphSize.init(rawValue:)) ?? settings.glyphSize
    settings.speed = try option("--speed") { Double($0).flatMap { ZlyvaSettings.speedRange.contains($0) ? $0 : nil } } ?? settings.speed
    settings.glow = try option("--glow") { Double($0).flatMap { ZlyvaSettings.glowRange.contains($0) ? $0 : nil } } ?? settings.glow

    if arguments.contains("--help") {
        print(usage)
    } else if let path = try option("--glyph-sheet") {
        try writePNG(glyphSheet(), to: path)
    } else if arguments.contains("--bench") {
        try benchmark(settings: settings, frames: option("--frames") { Int($0).flatMap { (20...1_000_000).contains($0) ? $0 : nil } } ?? 300)
    } else if let path = try option("--snapshot") {
        let image = try renderSnapshot(
            size: option("--size", parseSize) ?? CGSize(width: 2560, height: 1440), settings: settings,
            seed: option("--seed") { UInt64($0) } ?? 1,
            time: option("--time") { Double($0).flatMap { (0...3600).contains($0) ? $0 : nil } } ?? 10
        )
        try writePNG(image, to: path)
    } else {
        let startAt = try option("--start-at") { Double($0).flatMap { (0...3600).contains($0) ? $0 : nil } } ?? 0
        PreviewApp.run(settings: settings, fullScreen: arguments.contains("--fullscreen"), startAt: startAt)
    }
}

do {
    try run()
} catch let error as UsageError {
    FileHandle.standardError.write(Data("\(error.text)\n\n\(usage)\n".utf8))
    exit(2)
}
