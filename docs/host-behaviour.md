# How macOS hosts Zlyva

## Checked on macOS 27.0.1, 2026-12-23

In a small test program that loads the installed bundle, with one window on each
display. This is **not** the system's own `legacyScreenSaver` host.

- The bundle loads and exposes `ZlyvaSaverView`; Metal is available.
- The first test build drew about 60 frames per second on both displays (LG
  UltraFine and the built-in panel) for 4 seconds.
- The finished saver loads, starts, and stops on both displays, and its options
  window opens at the right size. Its frames were **not** seen on a display: the
  Mac had locked and its displays were asleep, so macOS sent no frame callbacks.
  The renderer itself was checked off screen, in tests and with `--bench`.

## Not checked yet: needs someone at the Mac

Select Zlyva in System Settings and start it with `open -a ScreenSaverEngine`.
Then read the log:

    /usr/bin/log show --info --last 10m --predicate 'subsystem == "local.zlyva.saver"'

A line with `frames=` appears for each display every 600 frames.

- [ ] Both displays show the rain.
- [ ] One host process or one per display.
- [ ] `isPreview` is false full screen and true in System Settings.
- [ ] Which stop signals arrive after dismissal.
- [ ] No frames are drawn after dismissal.
- [ ] Options survive a restart.
- [ ] Lock and unlock, display sleep and wake.
- [ ] The host exits about two seconds after dismissal, but not while the preview
      in System Settings is open.
- [ ] One hour on both displays: memory of the host grows by less than 20 MB.
