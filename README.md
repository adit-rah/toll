# Renders

Commit `dc0c02d62` · 2026-12-31 21:09 UTC · Xcode 27.2 · iPhone-SE-3rd-generation iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light |
|---|---|
| `motion new-page-tonight+0630: tap --label "I’m up"; wait 4` | ![](light/motion-new-page-tonight-0630-tap-label-I-m-up-wait-4/screen.png) [motion](light/motion-new-page-tonight-0630-tap-label-I-m-up-wait-4/motion.mp4) |
| `motion new-page-tonight+0630: tap --label "I’m up"; wait 4.1` | ![](light/motion-new-page-tonight-0630-tap-label-I-m-up-wait-4-1/screen.png) [motion](light/motion-new-page-tonight-0630-tap-label-I-m-up-wait-4-1/motion.mp4) |
| `motion new-page-tonight+2246: tap --label "Lock later"; wait 1.2; tap --label "Back"; wait 1.2; tap --label "Lock later"; wait 1.2; tap --label "Back"; wait 1.2` | ![](light/motion-new-page-tonight-2246-tap-label-Lock-later-wait-1-2-t/screen.png) [motion](light/motion-new-page-tonight-2246-tap-label-Lock-later-wait-1-2-t/motion.mp4) |
| `motion new-page-tonight+2246: tap --label "Lock now"; wait 1.2; tap --label "Back"; wait 1.2; tap --label "Lock now"; wait 1.2; tap --label "Back"; wait 1.2` | ![](light/motion-new-page-tonight-2246-tap-label-Lock-now-wait-1-2-tap/screen.png) [motion](light/motion-new-page-tonight-2246-tap-label-Lock-now-wait-1-2-tap/motion.mp4) |
| `motion new-page-lock-now+2245: tap --label "Lock apps now"; wait 1; tap --label "Undo"; wait 4` | ![](light/motion-new-page-lock-now-2245-tap-label-Lock-apps-now-wait-1/screen.png) [motion](light/motion-new-page-lock-now-2245-tap-label-Lock-apps-now-wait-1/motion.mp4) |
| `motion new-page-lock-now+2245: tap --label "Lock apps now"; wait 7; tap --label "Undo"; wait 4` | ![](light/motion-new-page-lock-now-2245-tap-label-Lock-apps-now-wait-7/screen.png) [motion](light/motion-new-page-lock-now-2245-tap-label-Lock-apps-now-wait-7/motion.mp4) |
| `motion new-page-tonight+0631+locked: tap --label "I’m up"; wait 2` | ![](light/motion-new-page-tonight-0631-locked-tap-label-I-m-up-wait-2/screen.png) [motion](light/motion-new-page-tonight-0631-locked-tap-label-I-m-up-wait-2/motion.mp4) |
| `motion new-page-tonight+2246: tap --label "Last reminder"; wait 1; swipe --start-x 40 --start-y 500 --end-x 170 --end-y 500 --duration 1; wait 1; swipe --start-x 40 --start-y 500 --end-x 170 --end-y 500 --duration 1; wait 1; swipe --start-x 40 --start-y 500 --end-x 170 --end-y 500 --duration 1; wait 1; swipe --start-x 40 --start-y 500 --end-x 170 --end-y 500 --duration 1; wait 1; swipe --start-x 40 --start-y 500 --end-x 170 --end-y 500 --duration 1; wait 1; swipe --start-x 40 --start-y 500 --end-x 170 --end-y 500 --duration 1; wait 1; swipe --start-x 40 --start-y 500 --end-x 170 --end-y 500 --duration 1; wait 1; swipe --start-x 40 --start-y 500 --end-x 170 --end-y 500 --duration 1; wait 1` | ![](light/motion-new-page-tonight-2246-tap-label-Last-reminder-wait-1-/screen.png) [motion](light/motion-new-page-tonight-2246-tap-label-Last-reminder-wait-1-/motion.mp4) |
| `motion new-page-tonight+2246: tap -x 304 -y 625; wait 1.5; tap -x 65 -y 625; wait 1.5; tap -x 224 -y 625; wait 1.5; tap -x 65 -y 625; wait 1.5` | ![](light/motion-new-page-tonight-2246-tap-x-304-y-625-wait-1-5-tap-x-/screen.png) [motion](light/motion-new-page-tonight-2246-tap-x-304-y-625-wait-1-5-tap-x-/motion.mp4) |

Job 20261231T205339Z-18d3dc7d.
