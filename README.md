# Zlyva

A macOS screen saver: streams of glowing glyphs fall down a dark, slightly curved
monitor. It is made to be seen from across the room. *Zlyva* (злива) is Ukrainian
for a downpour.

- **Flat**: glyphs fall straight down the glass.
- **Depth**: the camera flies slowly forward between the streams.
- **Alternating** (default): four minutes of each, with a smooth transition.

![Flat mode](docs/images/flat.jpg)
![Depth mode](docs/images/depth.jpg)

The 64 glyphs are original: digits, fragments of Ukrainian letters, and invented
signs.

![The glyph set](docs/images/glyphs.png)

## Requirements

Apple silicon, macOS 27 or later, and Xcode 27 to build. No other dependencies.

## Install

    Scripts/install.sh

Then choose **Zlyva** in System Settings, in the screen saver section. Options are
behind the button next to it: palette, mode, glyph size, speed, and glow. They
apply the next time the saver starts.

To uninstall, delete `~/Library/Screen Savers/Zlyva.saver`.

## Develop

    swift test
    swift run ZlyvaPreview                              # window with live controls
    swift run ZlyvaPreview --fullscreen                 # every display, Esc quits
    swift run ZlyvaPreview --start-at 235               # just before the transition
    swift run ZlyvaPreview --snapshot out.png --mode depth --time 12
    swift run -c release ZlyvaPreview --bench
    swift run ZlyvaPreview --help

`ZlyvaCore` holds the simulation, the glyphs, and the Metal renderer. `ZlyvaSaver`
and `ZlyvaPreview` are thin shells around it. Shaders are Swift strings compiled at
run time, so the optional Metal Toolchain is not needed.

See `docs/host-behaviour.md` for what is known about how macOS runs the saver, and
`docs/superpowers/` for the design and the plan.

## License

[MIT](LICENSE)
