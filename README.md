# Renders

Commit `1e9cf8e23` · 2026-12-31 11:37 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light |
|---|---|
| `motion new-page-lock-now+2015: tap --label "Lock apps now"; tap -x 201 -y 770; wait 7` | ![](light/motion-new-page-lock-now-2015-tap-label-Lock-apps-now-tap-x-/screen.png) [motion](light/motion-new-page-lock-now-2015-tap-label-Lock-apps-now-tap-x-/motion.mp4) |
| `motion new-page-lock-now+2015: tap -x 201 -y 812; wait 3` | ![](light/motion-new-page-lock-now-2015-tap-x-201-y-812-wait-3/screen.png) [motion](light/motion-new-page-lock-now-2015-tap-x-201-y-812-wait-3/motion.mp4) |

Job 20261231T112942Z-e5f87118.
