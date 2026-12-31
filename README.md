# Renders

Commit `4b4d732d8` · 2026-12-31 13:20 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light |
|---|---|
| `motion new-page-lock-now+2015: tap --label "Lock apps now"; tap -x 200 -y 250; tap -x 150 -y 825; tap -x 60 -y 825; wait 7` | ![](light/motion-new-page-lock-now-2015-tap-label-Lock-apps-now-tap-x-/screen.png) **a step failed: the picture is not after it** (steps.txt) [motion](light/motion-new-page-lock-now-2015-tap-label-Lock-apps-now-tap-x-/motion.mp4) |
| `motion new-page-lock-now+2016: tap --label "Lock apps now"; tap -x 200 -y 250; tap -x 150 -y 825; tap -x 60 -y 825; wait 7` | ![](light/motion-new-page-lock-now-2016-tap-label-Lock-apps-now-tap-x-/screen.png) **a step failed: the picture is not after it** (steps.txt) [motion](light/motion-new-page-lock-now-2016-tap-label-Lock-apps-now-tap-x-/motion.mp4) |
| `motion new-page-lock-now+2017: tap --label "Lock apps now"; tap -x 200 -y 250; tap -x 150 -y 825; tap -x 60 -y 825; wait 7` | ![](light/motion-new-page-lock-now-2017-tap-label-Lock-apps-now-tap-x-/screen.png) **a step failed: the picture is not after it** (steps.txt) [motion](light/motion-new-page-lock-now-2017-tap-label-Lock-apps-now-tap-x-/motion.mp4) |
| `motion new-page-lock-now+2018: tap --label "Lock apps now"; tap --label "Undo"; tap --label "Lock now"; tap --label "Lock apps now"; wait 7` | ![](light/motion-new-page-lock-now-2018-tap-label-Lock-apps-now-tap-la/screen.png) **a step failed: the picture is not after it** (steps.txt) [motion](light/motion-new-page-lock-now-2018-tap-label-Lock-apps-now-tap-la/motion.mp4) |

Job 20261231T131522Z-711aa6ed.
