# How macOS hosts Zlyva

## Checked on macOS 27.0.1, 2026-12-23

In a small test program that loads the installed bundle, with one 320x200 window
on each display. This is **not** the system's own `legacyScreenSaver` host.

- The bundle loads and exposes `ZlyvaSaverView`; Metal is available.
- Both displays (LG UltraFine and the built-in panel) drew about 60 frames per
  second for 4 seconds.
- `stopAnimation` ended drawing on both. No `deinit` was logged in the second
  before the program quit, so release of the view still needs a test.

## Not checked yet: needs someone at the Mac

Select Zlyva in System Settings and start it with `open -a ScreenSaverEngine`.
Then read the log:

    /usr/bin/log show --last 10m --predicate 'subsystem == "local.zlyva.saver"'

- [ ] Both displays show the rain.
- [ ] One host process or one per display.
- [ ] `isPreview` is false full screen and true in System Settings.
- [ ] Which stop signals arrive after dismissal.
- [ ] No frames are drawn after dismissal.
- [ ] Options survive a restart.
- [ ] Lock and unlock, display sleep and wake.
