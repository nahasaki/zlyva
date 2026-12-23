# Zlyva Screen Saver Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a macOS screen saver that shows glowing glyph rain, flat and in 3D, readable from across a room.

**Architecture:** `ZlyvaCore` holds simulation, glyphs, and the Metal renderer and knows nothing about screen savers. `ZlyvaSaver` wraps it in a `.saver` bundle; `ZlyvaPreview` wraps it in a window and a snapshot command. The simulation runs on the CPU and emits glyph instances; the GPU draws them, adds bloom, and composites.

**Tech Stack:** Swift 6.4, SwiftPM (no Xcode project), Metal, AppKit, SwiftUI for the options sheet, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-23-zlyva-screensaver-design.md`

## Global Constraints

- Apple silicon, macOS 27 or later. No third-party dependencies.
- Targets: 5120x2880 at 60 Hz and 3456x2234, both running at once at 60 fps.
- Original work only: no film glyphs, no katakana (mirrored or not), no fan fonts, no green preset, no film title or logo.
- Output is standard dynamic range on both displays; HDR is internal only.
- No full-screen flashes or strobing.
- Bundle identifier `local.zlyva.saver`; principal class `ZlyvaSaverView`; installed to `~/Library/Screen Savers/Zlyva.saver`.
- Code, comments, and commits in English.
- **Shaders are Swift string constants compiled with `device.makeLibrary(source:options:)`.** The Metal Toolchain is not installed on this Mac, so `.metal` files fail to build. Never use `Bundle.module`: inside the saver the main bundle is the system host.

Verified on this Mac with a throwaway package: a dynamic library product copied to `Contents/MacOS/` and signed ad hoc loads through `Bundle`, exposes its principal class, and compiles shaders at run time. This was not tested inside the system host; Task 1 does that.

## Review Focus

1. **Wake from sleep** delivers one huge time step: the rain continues smoothly and does not jump (Task 3).
2. **Missing or corrupt saved options:** each bad value falls back to its default; the saver still starts (Task 2).
3. **Zero-sized or resized view**, as when a display is unplugged: the frame is skipped, no crash (Tasks 2 and 5).
4. **Repeated start and stop:** never more than one display link per view, and nothing left running (Task 5).
5. **Portrait or ultra-wide display:** glyphs keep their proportions and the rain fills the width (Task 2).

## File Structure

| Path | Responsibility |
|---|---|
| `Package.swift` | Products: `ZlyvaCore`, dynamic library `ZlyvaSaver`, executable `ZlyvaPreview` |
| `Sources/ZlyvaCore/Settings.swift` | Options, defaults, persistence |
| `Sources/ZlyvaCore/RainGrid.swift` | Cell proportions for a view size |
| `Sources/ZlyvaCore/SeededRandom.swift` | Repeatable random numbers |
| `Sources/ZlyvaCore/RainField.swift` | Falling streams, fading, glyph changes |
| `Sources/ZlyvaCore/ModeClock.swift` | Flat/depth blend over time; shared clock |
| `Sources/ZlyvaCore/DepthSpace.swift` | Stream positions and camera travel |
| `Sources/ZlyvaCore/RainEngine.swift` | Ties the above together, emits instances |
| `Sources/ZlyvaCore/Glyphs/` | `GlyphSource`, `HandDrawnGlyphs`, `GlyphAtlas` |
| `Sources/ZlyvaCore/Render/` | `RainRenderer`, `Palette`, `Shaders`, `RainView`, `Snapshot` |
| `Sources/ZlyvaSaver/` | `ZlyvaSaverView`, `HostLifecycle`, `OptionsSheet` |
| `Sources/ZlyvaPreview/main.swift` | Live window and command-line tools |
| `Scripts/build-saver.sh`, `Scripts/install.sh` | Bundle, sign, install |
| `Tests/ZlyvaCoreTests/`, `Tests/ZlyvaSaverTests/` | One test file per source file |

---

### Task 1: Host risk check

Proves approach A on this Mac before anything else is built. **Needs the owner at the Mac.**

**Files:** Create `Package.swift`, `.gitignore` (`.build/`, `dist/`, `.DS_Store`), `Sources/ZlyvaCore/SeededRandom.swift`, `Sources/ZlyvaSaver/ZlyvaSaverView.swift`, `Scripts/build-saver.sh`, `Scripts/install.sh`, `Tests/ZlyvaCoreTests/SeededRandomTests.swift`, `docs/host-behaviour.md`

**Interfaces — Produces:**
- `public struct SeededRandom: RandomNumberGenerator, Sendable { public init(seed: UInt64) }` (SplitMix64)
- `@objc(ZlyvaSaverView) public final class ZlyvaSaverView: ScreenSaverView`
- `Scripts/build-saver.sh` writes `dist/Zlyva.saver`; `Scripts/install.sh` builds, copies it into place, and quits any running `legacyScreenSaver` so the new build loads.

`Package.swift` starts with `ZlyvaCore`, `ZlyvaSaver`, and `ZlyvaCoreTests`. Later tasks add their own targets, because SwiftPM rejects a target with no sources.

- [ ] **Step 1:** Run `git init`, add `.gitignore`, then commit it with the existing `docs/` as `docs: add design and plan`.
- [ ] **Step 2: Write the failing test** `sameSeedRepeats`:
```swift
var a = SeededRandom(seed: 7), b = SeededRandom(seed: 7), c = SeededRandom(seed: 8)
let first = a.next()
#expect(first == b.next()); #expect(first != c.next())
```
- [ ] **Step 3:** Run `swift test`. Expected: FAIL, `SeededRandom` not found. Implement it; run again; expected: PASS.
- [ ] **Step 4:** Implement a minimal `ZlyvaSaverView`: a `CAMetalLayer` cleared through Metal to a slowly drifting dim amber, driven by `NSView.displayLink(target:selector:)`, not `animateOneFrame`. Its options sheet has one button that increments a counter saved with `ScreenSaverDefaults(forModuleWithName: "local.zlyva.saver")`.
- [ ] **Step 5:** Log through `Logger(subsystem: "local.zlyva.saver", category: "host")`: process ID, `isPreview`, frame, screen name, counter value, `init`/`startAnimation`/`stopAnimation`/`deinit`, the distributed notifications `com.apple.screensaver.willstop` and `com.apple.screensaver.didstop`, and one line per 60 frames.
- [ ] **Step 6:** Write both scripts. Verify: `Scripts/build-saver.sh && codesign -v dist/Zlyva.saver` exits 0.
- [ ] **Step 7:** Install, have the owner select Zlyva in System Settings, and start it with `open -a ScreenSaverEngine`. Run three start/dismiss cycles, one lock and unlock, and one display sleep and wake.
- [ ] **Step 8:** Record in `docs/host-behaviour.md`, with log excerpts: does each display show it; one process or two; is `isPreview` correct; which stop signals arrive; do frames continue after dismissal; does the counter survive a restart.
- [ ] **Step 9: Gate.** Stop and ask the owner if the second display stays black (offer approach B), if frames continue after dismissal even when the process calls `exit(0)` on `willstop`, or if the counter cannot be saved by any route.
- [ ] **Step 10:** Commit `feat: add minimal saver and record host behaviour`.

### Task 2: Settings and grid

**Files:** Create `Settings.swift`, `RainGrid.swift` in `Sources/ZlyvaCore/`; tests `SettingsTests.swift`, `RainGridTests.swift`

**Interfaces — Produces:**
```swift
public enum PaletteChoice: String, CaseIterable, Sendable { case amber, cold, amberCold }
public enum RainMode: String, CaseIterable, Sendable { case flat, depth, alternating }
public enum GlyphSize: String, CaseIterable, Sendable { case small, medium, large } // 75, 55, 40 columns at 16:9
public struct ZlyvaSettings: Equatable, Sendable {
  public var palette = PaletteChoice.amberCold, mode = RainMode.alternating, glyphSize = GlyphSize.medium
  public var speed = 1.0   // 0.5...1.5
  public var glow = 1.0    // 0...1.5
  public init(); public init(from: UserDefaults); public func save(to: UserDefaults)
}
public struct RainGrid: Equatable, Sendable { // view height is 1 world unit
  public let columns: Int, rows: Int; public let cellWidth: Float, cellHeight: Float
  public init?(size: CGSize, glyphSize: GlyphSize)
}
```

- [ ] **Step 1: Write failing tests.** Use a throwaway `UserDefaults(suiteName:)`.
```swift
// roundTrip: save non-default values, load, #expect equal
// emptyStoreGivesDefaults: #expect(ZlyvaSettings(from: empty) == ZlyvaSettings())
// badValuesFallBack: palette "green", mode 5, speed "fast", glow .nan  -> all defaults
// outOfRangeClamps: speed 99 -> 1.5, glow -1 -> 0
#expect(RainGrid(size: .init(width: 5120, height: 2880), glyphSize: .medium)?.columns == 55)
#expect(RainGrid(size: .init(width: 3456, height: 2234), glyphSize: .medium)?.columns == 48)
#expect(RainGrid(size: .init(width: 2880, height: 5120), glyphSize: .medium)?.columns == 17)
#expect(RainGrid(size: .zero, glyphSize: .medium) == nil)
// everyShape (the sizes above plus 5120x1440): cellHeight / cellWidth == 1.25 within 0.001,
//   columns * cellWidth == aspect within 0.001, rows * cellHeight >= 1
```
- [ ] **Step 2:** Run `swift test`. Expected: FAIL, types not found.
- [ ] **Step 3:** Implement. `columns = max(4, round(reference * aspect / (16/9)))`; `rows` rounds up.
- [ ] **Step 4:** Run `swift test`. Expected: PASS. Commit `feat: add settings and grid`.

### Task 3: Rain simulation

**Files:** Create `RainField.swift`; test `RainFieldTests.swift`

**Interfaces — Consumes:** `SeededRandom`. **Produces:**
```swift
public struct RainCell: Equatable, Sendable { public var stream: Int, row: Int, glyph: Int; public var brightness: Float; public var isHead: Bool }
public struct RainField: Sendable {
  public init(streams: Int, rows: Int, glyphCount: Int, seed: UInt64)
  public mutating func advance(by seconds: Double, speed: Double)
  public var cells: [RainCell] { get } // row 0 is the top; only visible cells
}
```
Starting values, kept together in `RainField.Tuning`: 4-9 rows per second, tail 10-22 rows, pause 0.5-5 s, decay `exp(-age / 1.1)` where age is the time since the head passed that row. Every 0.25 s each lit glyph has a 4% chance to change. Start streams at random phases so the first frame is not empty.

- [ ] **Step 1: Write failing tests** (55 streams, 25 rows, 64 glyphs):
```swift
// sameSeedSameRain: two fields, seed 1, 600 steps of 1/60 -> cells equal; seed 2 -> not equal
// glyphsStayInPlace: a lit cell keeps stream and row while its brightness only falls
// headIsBrightest: per stream, brightness strictly falls from head upwards; head == 1
// mostlyBlack: averaged over 60 s, cells.count / (55 * 25) is in 0.15...0.45
// hugeStepIsClamped: advance(by: 3600) leaves cells equal to advance(by: 0.1)
// zeroAndNegativeSteps: advance(by: 0) and advance(by: -1) change nothing
// noStrobe: total brightness never changes by more than 5% between 1/60 s steps over 60 s
```
- [ ] **Step 2:** Run `swift test --filter RainField`. Expected: FAIL.
- [ ] **Step 3:** Implement. A glyph is a hash of seed, stream, pass number, row, and its last change, so no per-cell storage is needed.
- [ ] **Step 4:** Run again. Expected: PASS. Commit `feat: add rain simulation`.

### Task 4: Glyph set and atlas

**Files:** Create `Glyphs/GlyphSource.swift`, `Glyphs/HandDrawnGlyphs.swift`, `Glyphs/GlyphAtlas.swift`, `Sources/ZlyvaPreview/main.swift`; modify `Package.swift` (add the `ZlyvaPreview` executable); test `GlyphTests.swift`

The spec lists glyphs after the flat renderer. They come first here because the renderer needs the atlas, and a sheet is enough to judge the shapes. The owner sees them moving in Task 6.

**Interfaces — Produces:**
```swift
public protocol GlyphSource: Sendable {
  var count: Int { get }
  func outline(at index: Int) -> CGPath // filled, non-zero winding, inside the unit square, y up
}
public struct HandDrawnGlyphs: GlyphSource { public init() } // count == 64
public struct GlyphAtlas: Sendable {
  public let columns: Int, rows: Int, cellWidth: Int, cellHeight: Int // 8 x 8 cells of 96 x 120 px
  public let pixels: [UInt8]                                          // signed distance, 128 = edge
  public init(source: some GlyphSource)
}
```
`GlyphSource` is the seam for a future font: it exposes filled outlines, which strokes and fonts can both supply.

- [ ] **Step 1: Write failing tests:**
```swift
// everyGlyphIsUsable: 64 glyphs; each outline non-empty and inside the unit square; ink covers 12%...50% of it
// glyphsAreDistinct: rasterised at 24 x 30, every pair differs in at least 8% of pixels
// atlasMarksInside: for a test source with one centred square, centre pixel > 128, corner < 128, edge within 128 +/- 12
// neighboursDoNotBleed: every cell's border pixels are < 128
```
- [ ] **Step 2:** Run `swift test --filter Glyph`. Expected: FAIL.
- [ ] **Step 3:** Draw the set as strokes: 10 digits, 24 fragments of Ukrainian letters, 30 invented signs. Stroke width 0.14 of the cell, round or square ends chosen per glyph, and cuts of 0.05 as close-up detail. Build outlines with `CGPath.copy(strokingWithWidth:...)` and `subtracting`.
- [ ] **Step 4:** Implement the atlas: rasterise each outline at 2x with Core Graphics, then a two-pass exact distance transform. Run the tests. Expected: PASS.
- [ ] **Step 5:** Add `swift run ZlyvaPreview --glyph-sheet out.png`: all 64 glyphs, large and at rain size, amber on black.
- [ ] **Step 6: Owner review.** Show the sheet; redraw what the owner rejects. If they dislike the whole set, stop and offer the font route from Later.
- [ ] **Step 7:** Commit `feat: add original glyph set and distance-field atlas`.

### Task 5: Flat rendering and preview

**Files:** Create `RainEngine.swift`, `Render/Palette.swift`, `Render/Shaders.swift`, `Render/RainRenderer.swift`, `Render/RainView.swift`, `Render/Snapshot.swift`; modify `Sources/ZlyvaPreview/main.swift`; tests `RainEngineTests.swift`, `RenderTests.swift`, `RainViewTests.swift`

**Interfaces — Consumes:** Tasks 2-4. **Produces:**
```swift
public struct GlyphInstance { public var position: SIMD3<Float> /* z = distance */, width: Float, glyph: UInt32, brightness: Float, head: Float }
public struct Palette: Sendable { public let head: SIMD3<Float>, tail: SIMD3<Float>; public init(_ choice: PaletteChoice) } // linear RGB
public struct RainEngine {
  public init(size: CGSize, settings: ZlyvaSettings, seed: UInt64, glyphCount: Int)
  public mutating func resize(to: CGSize)
  public mutating func advance(by seconds: Double)
  public var instances: [GlyphInstance] { get }
}
public final class RainRenderer { public init(device: MTLDevice, glyphs: some GlyphSource) throws
  public func encode(_ instances: [GlyphInstance], settings: ZlyvaSettings, into: MTLTexture, commands: MTLCommandBuffer) }
@MainActor public final class RainView: NSView { public init(frame: NSRect, settings: ZlyvaSettings, seed: UInt64)
  public var settings: ZlyvaSettings; public func start(); public func stop(); public private(set) var isRunning: Bool }
public func renderSnapshot(size: CGSize, settings: ZlyvaSettings, seed: UInt64, time: Double) throws -> CGImage
```
Palette values (head, tail): amber `(1, .82, .45)`, `(1, .50, .08)`; cold `(.90, .96, 1)`, `(.45, .70, 1)`; amberCold `(.82, .92, 1)`, `(1, .50, .08)`.
Projection: a plane at distance 1 fills the view height exactly. Draw into `rgba16Float` with additive blending, heads at 6x intensity; output `bgra8Unorm_srgb` with `wantsExtendedDynamicRangeContent = false`.

- [ ] **Step 1: Write failing tests** (snapshots at 640x360, time 10):
```swift
// flatFillsView: flat instances all have z == 1, x within +/- aspect/2, y within +/- (0.5 + cellHeight)
// emptyViewIsSafe: RainEngine(size: .zero, ...) has no instances; resize to 640x360 then produces some
// snapshotRepeats: same seed -> identical bytes; other seed -> different
// amberIsWarm: summed red > green > blue; coldIsCool: blue > red
// startStopIsIdempotent: start() x3 then stop() -> isRunning false; start() -> true
// stoppedViewIsReleased: after stop(), a weak reference to the view becomes nil
```
- [ ] **Step 2:** Run `swift test`. Expected: the new tests FAIL.
- [ ] **Step 3:** Implement the engine and renderer: instanced quads, distance-field edge softened with `fwidth`, at most three frames in flight.
- [ ] **Step 4:** Implement `RainView`. The display link exists only between `start()` and `stop()`; `stop()` also releases the renderer. Skip the frame if the drawable is missing or empty. If Metal setup fails, stay black and log the error.
- [ ] **Step 5:** Extend the preview: a window with live controls for every setting, `--fullscreen` (every display, Esc quits), and `--snapshot out.png --mode flat --palette amberCold --time 10 --seed 1 --size 2560x1440`.
- [ ] **Step 6:** Run `swift test`. Expected: PASS. Render a snapshot and look at it: upright glyphs, sharp edges, clear black gaps. Commit `feat: render flat rain with preview app`.

### Task 6: Glow and CRT treatment

**Files:** Modify `Render/Shaders.swift`, `Render/RainRenderer.swift`; test `LightTests.swift`

**Interfaces:** `encode` keeps its signature. Settings drive everything; `glow` scales both bloom layers.

- [ ] **Step 1: Write failing tests** (640x360, time 10):
```swift
// glowSpreads: glow 1 lights at least 2x as many pixels above 2% luminance as glow 0
// glowZeroIsClean: at glow 0, a pixel 3 cells from any glyph is below 1%
// notHarsh: mean luminance < 0.15 for every palette at glow 1.5
// headsKeepColour: with palette amber, no more than 0.5% of pixels are pure white
// cornersAreDarker: with a uniform test field, corner luminance is 60...90% of the centre
```
- [ ] **Step 2:** Run `swift test --filter Light`. Expected: FAIL.
- [ ] **Step 3:** Implement bloom from half resolution: a tight halo (about 0.3 cell radius) and a wide glow from a downsample/upsample chain (about 6 cells). Tone-map with a curve that keeps hue.
- [ ] **Step 4:** In the final pass add scanlines at 6% depth, slight barrel curvature (2% at the corners), a vignette, and one-bit noise dithering so the dark glow does not band. Scanline pitch follows output height (about 480 lines), so it looks the same on both displays.
- [ ] **Step 5:** Run `swift test`. Expected: PASS.
- [ ] **Step 6: Owner review from across the room,** by day and at night, using the full-screen preview in all three palettes. Record the agreed values as the defaults. Commit `feat: add glow and CRT treatment`.

### Task 7: Depth mode and transitions

**Files:** Create `ModeClock.swift`, `DepthSpace.swift`; modify `RainEngine.swift`; tests `ModeClockTests.swift`, `DepthSpaceTests.swift`

**Interfaces — Produces:**
```swift
public enum ModeClock { public static func blend(mode: RainMode, elapsed: Double) -> Float } // 0 flat, 1 depth
@MainActor public final class SharedClock { public static let shared: SharedClock
  public func join(); public func leave(); public var elapsed: Double { get } } // restarts when the first view joins
public struct DepthSpace: Sendable {
  public init(streams: Int, aspect: Float, seed: UInt64)
  public mutating func advance(by seconds: Double, speed: Double)
  public func position(of stream: Int) -> SIMD3<Float>
  public static func fade(distance: Float) -> Float
}
```
`RainEngine` gains `public var elapsed: Double`, set from `SharedClock` by `RainView` and from `time` by snapshots.
Starting values: 260 streams at distances 0.3-4, glyphs 1.6x the flat size so distant ones stay readable, travel 0.15 units per second, sideways drift of 0.05 over 40 s. A stream nearer than 0.3 returns to the far end with a new x. `fade` is 0 up to 0.35, rises to 1 at 0.7, stays 1 to 2.5, and falls to 0 at 4.

- [ ] **Step 1: Write failing tests:**
```swift
// alternating: blend at 0, 239, 244, 248, 487, 492, 496 s == 0, 0, 0.5, 1, 1, 0.5, 0 (within 0.01)
// fixedModes: flat is always 0, depth always 1
// clockRestarts: join, wait, leave, join -> elapsed near 0; a second join does not reset it
// streamsRecycle: over 120 s every distance stays in 0.3...4 and every stream recycles at least once
// recyclingIsInvisible: whenever a distance jumps, fade is 0 before and after
// fadeCurve: fade(0.3) == 0, fade(1) == 1, fade(2.5) == 1, fade(4) == 0
// blendZeroIsFlat: engine instances at blend 0 equal those of flat mode
// transitionIsSmooth: from 240 to 248 s, summed brightness changes under 5% per 1/60 s step
```
- [ ] **Step 2:** Run `swift test`. Expected: the new tests FAIL.
- [ ] **Step 3:** Implement. The flat plane and the depth streams are two `RainField`s. During a transition each flat column slides to its own distance (between 0.4 and 3.5) as the camera starts to move, while depth streams fade in over blend 0-0.7 and the flat ones fade out over 0.6-1. Returning plays the same path backwards.
- [ ] **Step 4:** Run `swift test`. Expected: PASS.
- [ ] **Step 5: Owner review:** full-screen depth mode, then one transition each way (add `--start-at 235` to the preview). Adjust travel speed and density. Commit `feat: add depth mode and transitions`.

### Task 8: The real screen saver

**Files:** Modify `Sources/ZlyvaSaver/ZlyvaSaverView.swift`; create `HostLifecycle.swift`, `OptionsSheet.swift` there; modify `Package.swift` (add `ZlyvaSaverTests`); test `Tests/ZlyvaSaverTests/HostLifecycleTests.swift`

**Interfaces — Consumes:** `RainView`, `ZlyvaSettings`, `SharedClock`, and the findings in `docs/host-behaviour.md`. **Produces:**
```swift
@MainActor final class HostLifecycle {
  init(exit: @escaping () -> Void)
  func started(_ id: ObjectIdentifier, isPreview: Bool); func stopped(_ id: ObjectIdentifier)
  func screenSaverWillStop() // stops full-screen views, then requests exit if allowed
}
```

- [ ] **Step 1: Write failing tests** with a fake `exit`:
```swift
// exitsAfterDismissal: one full-screen view started, willStop -> exit called once
// neverExitsWithPreview: a preview is running, willStop -> exit not called
// repeatedStop: willStop twice -> exit called once
```
- [ ] **Step 2:** Run `swift test --filter HostLifecycle`. Expected: FAIL. Implement; expected: PASS. If Task 1 showed that the host stops by itself, leave out the exit call and its tests.
- [ ] **Step 3:** Host `RainView` in `ZlyvaSaverView`. Load settings in `startAnimation`, seed each display from its display ID and the start time, and decide preview or full screen by the rule Task 1 found reliable.
- [ ] **Step 4:** Build the SwiftUI options sheet: palette, mode, glyph size, speed, glow, Reset, Cancel, OK. OK saves; Cancel changes nothing. Changes apply on the next start.
- [ ] **Step 5:** Install and check on both displays: options survive a restart, both switch modes together, the rain differs, and the small preview in System Settings works. Commit `feat: ship rain as a screen saver`.

### Task 9: Performance and acceptance

**Files:** Modify `Sources/ZlyvaPreview/main.swift`, `Render/RainRenderer.swift` if needed; create `README.md`

- [ ] **Step 1:** Add `swift run -c release ZlyvaPreview --bench`: 300 offscreen frames at each display size, depth mode, glow 1.5, printing median and 95th-percentile GPU time.
- [ ] **Step 2:** The two 95th percentiles must total under 12 ms. If not, drop bloom to quarter resolution first and measure again.
- [ ] **Step 3:** Run the installed saver for one hour on both displays. Sample the host's memory at 5 and 60 minutes; growth must be under 20 MB.
- [ ] **Step 4:** After dismissal, wait 10 s and confirm through the log and Activity Monitor that no frames are drawn and the host uses no GPU. Repeat after lock and unlock, and after display sleep and wake.
- [ ] **Step 5:** Write `README.md`: what it is, build, install, uninstall, preview commands, options.
- [ ] **Step 6: Owner acceptance** from the usual distance, by day and at night. Commit `docs: add readme and finish acceptance`.

---

## Later (not in this plan)

- **Glyphs from a ready-made font (owner's idea).** Use it if the hand-drawn set does not look good. Add a `FontGlyphs: GlyphSource` that reads outlines with Core Text (`CTFontCreatePathForGlyph`) from a font whose licence allows modification, such as DotGothic16 or M PLUS 1 Code (SIL OFL). Check the licence file for a reserved font name and keep the notice in the repository. Pick signs that keep the set our own; the film-glyph and katakana limits above still apply. Atlas, renderer, and settings stay unchanged.
