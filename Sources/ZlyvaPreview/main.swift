import Foundation

let arguments = Array(CommandLine.arguments.dropFirst())

/// The value after a `--name` option.
func option(_ name: String) -> String? {
    guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
    return arguments[index + 1]
}

if let path = option("--glyph-sheet") {
    try writePNG(glyphSheet(), to: path)
} else {
    print("Usage: ZlyvaPreview --glyph-sheet out.png")
}
