import SwiftUI

/// The option controls, shared by the preview app and the screen saver's sheet.
public struct SettingsForm: View {
    @Binding private var settings: ZlyvaSettings

    public init(settings: Binding<ZlyvaSettings>) {
        _settings = settings
    }

    public var body: some View {
        Form {
            Picker("Palette", selection: $settings.palette) {
                Text("Amber").tag(PaletteChoice.amber)
                Text("Cold").tag(PaletteChoice.cold)
                Text("Amber with cold flashes").tag(PaletteChoice.amberCold)
            }
            Picker("Mode", selection: $settings.mode) {
                Text("Flat").tag(RainMode.flat)
                Text("Depth").tag(RainMode.depth)
                Text("Alternating").tag(RainMode.alternating)
            }
            Picker("Glyph size", selection: $settings.glyphSize) {
                Text("Small").tag(GlyphSize.small)
                Text("Medium").tag(GlyphSize.medium)
                Text("Large").tag(GlyphSize.large)
            }
            Slider(value: $settings.speed, in: ZlyvaSettings.speedRange) { Text("Speed") }
            Slider(value: $settings.glow, in: ZlyvaSettings.glowRange) { Text("Glow") }
        }
        .formStyle(.grouped)
    }
}
