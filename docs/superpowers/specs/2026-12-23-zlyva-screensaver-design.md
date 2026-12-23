# Zlyva: a glyph-rain screen saver for macOS

Status: approved by the owner on 2026-12-23.

Items marked **(owner)** were decided by the owner. Items marked **(call)** are
the author's proposals and can be changed.

## Intent

The owner watches the screen saver from across the room, not from the desk
**(owner)**. It should bring back the atmosphere of the late 1990s, when they saw
a certain film in its original run **(owner)**. Zlyva evokes that period through
its hardware: a dark room, a curved CRT, phosphor that fades slowly. It is an
original piece with its own name, glyphs, and palettes.

## Goals

- Read well from several metres away: silhouette, light, and rhythm over detail.
- A flat mode: glyph streams fall down the screen **(owner)**.
- A depth mode: the camera flies forward through the falling streams **(owner)**.
- A rich, convincing glow **(owner)**.
- Glyphs that are detailed enough to reward a closer look **(owner)**.
- Three phosphor palettes, selectable in the saver's options **(owner)**.
- Installs and behaves like a normal macOS screen saver **(owner)**.

## Non-goals

- Reproducing any film's glyph set, colours, title, logo, or scenes. No glyphs are
  extracted from footage or fan fonts, and there is no green preset **(call,
  approved by the owner)**.
- Sound, messages or text spelled out in the rain, interactivity.
- App Store distribution, notarization, or support for other people's Macs.
- macOS versions older than 27, or Intel Macs.

## Anti-goals (failure even if it technically works)

- From across the room it looks like flickering noise.
- It lights the room harshly at night.
- The host process keeps using the GPU after the saver is dismissed.
- One of the two displays stays black.

## Constraints

- Target machine: Apple M4 Pro, macOS 27.0.1, Xcode 27.1, Swift 6.4, Metal 4.
- Displays: 5120x2880 at 60 Hz and a 3456x2234 Retina panel, used together.
- Third-party savers load as `.saver` bundles inside the system's
  `legacyScreenSaver` host. Developers report these problems on macOS 14-26;
  behaviour on 27 is unknown and must be tested:
  - `stopAnimation` is often not called in normal use.
  - The host stays alive after dismissal, and old views pile up.
  - Third-party savers may not show on a secondary display (macOS 26).
  - Saved options may not persist.

## Approaches considered

- **A. `.saver` bundle plus a small preview app, sharing one render module.**
  Appears in System Settings and has an Options button. Depends on the system
  host and its bugs. **Picked (owner).**
- **B. A standalone background app** that watches for idle time and opens
  full-screen windows. Avoids the host's bugs, but must always run, is absent
  from the system list, and needs separate handling of screen lock. Fallback if
  the second display cannot be made to work under A.
- Pre-rendered video was dropped: it repeats, and options would need re-rendering.
- C, C++, and Rust were considered. The owner has no language preference, and
  the host loads native Cocoa bundles, so Swift with Metal is the direct route
  **(call)**.

## Design

### Components

1. **ZlyvaCore**: simulation, camera, glyph atlas, Metal renderer, settings
   model. Knows nothing about screen savers. Input: drawable, size, elapsed time,
   settings, random seed.
2. **Zlyva.saver**: a thin `ScreenSaverView` that hosts the renderer, manages its
   lifecycle, and shows the options sheet.
3. **ZlyvaPreview.app**: a window with the same renderer and live controls, for
   tuning without reinstalling. A development tool.

### Glyphs

- About 64 original glyphs **(call)**: digits redrawn in our own style, fragments
  of Ukrainian letters, and invented signs.
- Bold strokes and simple silhouettes, with small notches and cuts that show up
  close. Defined as vector strokes in the repository; no font dependency.
- The atlas takes outlines from a replaceable glyph source, so the set can be
  swapped without touching the renderer. See Future work.
- Rendered at build time or launch into a signed-distance-field atlas, so edges
  stay sharp when the camera passes close.

### Rain

- Default size gives about 55 columns across the 5K display **(call)**. The other
  display uses the same physical-looking proportion, not the same column count.
- Each stream has its own speed, length, and pause. Much of the screen is black.
- Glyphs stay in place while the bright head moves down; some change as they fade.
- The head flashes, then the tail decays slowly, like phosphor.
- Calm pace. No full-screen flashes or strobing.

### Modes

- **Flat**: one plane, facing the viewer.
- **Depth**: true 3D. Streams stand at different depths, and the camera moves
  slowly forward between them with slight drift. Streams passed by the camera
  are recycled in the distance. Far streams fade into black. Streams about to
  touch the camera fade out rather than fill the screen.
- **Alternating** (default): several minutes flat, then the camera eases into the
  depth, and later eases back **(call)**. Initial timing: 4 minutes each, with a
  transition of about 8 seconds. Both displays switch together on a shared
  clock; only the rain differs **(call)**.

### Light

- HDR rendering internally, then two bloom layers: a tight bright halo and a
  wide soft glow. Tone mapping keeps the heads from clipping to flat white.
- Output is standard dynamic range on both displays, so they match and the
  Retina panel does not light the room harshly at night **(call)**.
- Light CRT treatment: faint scanlines, slight curvature, vignette. It should be
  felt from afar, not noticed **(call)**.

### Palettes (owner)

1. **Amber**: warm heads and tails.
2. **Cold**: blue-white, like television light in a dark room.
3. **Amber with cold flashes** (default): near-white bluish heads, amber tails.

### Options

Palette **(owner)**; mode (flat, depth, alternating), glyph size, speed, and glow
strength **(call)**. Both displays share the options but use different random
seeds. Changes are saved and apply on the next start of the saver.

### Lifecycle and performance

- Stop rendering when the saver is dismissed, using both the view callbacks and
  the system's will-stop notification. If the host still lingers, exiting it is
  an acceptable last resort, but never while a preview is open.
- Target 60 fps on both displays at once. If the GPU cannot keep up, lower the
  resolution of the bloom first.
- If Metal setup fails, show black and log the reason.

## Order of work

1. **Risk check first:** a minimal Metal `.saver` on both displays. Verify it
   shows on both, stops after dismissal, and keeps a saved option. If the second
   display cannot be made to work, stop and switch to approach B with the owner.
   Also stop and ask the owner if the host keeps using the GPU after dismissal
   despite the permitted exit, or if options cannot be saved by any route.
2. Core renderer and preview app, flat mode.
3. Glyph set, reviewed with the owner on screen.
4. Glow, palettes, CRT treatment, tuned with the owner from across the room.
5. Depth mode and alternating transitions.
6. Options sheet, installation script, final check on both displays.

## Verification

- Unit tests for stream simulation, camera recycling, mode timing, and settings.
- Offscreen renders with a fixed seed for visual comparison.
- Manual: both displays, lock and wake, repeated start and stop, host GPU use
  after dismissal, a one-hour run without memory growth.
- Owner acceptance: viewed from the usual distance, by day and at night.

## Future work

- **Glyphs from a ready-made font (owner).** The owner is not sure the hand-drawn
  set will look good. If it does not, extract outlines from an existing font whose
  licence allows modification (SIL OFL, for example DotGothic16 or M PLUS 1 Code),
  keep its licence notice in the repository, and feed them in as another glyph
  source. Decide after the on-screen glyph review. Not in the first plan.

## Left to the builder

File layout, build setup, shader structure, exact timing curves, atlas size,
number of depth layers, and test tooling.
