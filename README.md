# Renders

Commit `17eca54` · 2026-12-31 22:52 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light |
|---|---|
| `motion new-page-tonight+2015: tap --label "Lock later"; wait 2; tap --label "Back"; wait 2` | ![](light/motion-new-page-tonight-2015-tap-label-Lock-later-wait-2-tap/screen.png) **a step failed: the picture is not after it** (steps.txt) [motion](light/motion-new-page-tonight-2015-tap-label-Lock-later-wait-2-tap/motion.mp4) |
| `motion new-page-tonight+2015: tap --label "Settings"; wait 2; tap --label "Tonight"; wait 2` | ![](light/motion-new-page-tonight-2015-tap-label-Settings-wait-2-tap-l/screen.png) **a step failed: the picture is not after it** (steps.txt) [motion](light/motion-new-page-tonight-2015-tap-label-Settings-wait-2-tap-l/motion.mp4) |
