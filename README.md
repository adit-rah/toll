# Renders

Commit `553679af` · 2026-12-30 13:51 UTC · Xcode 27.2 · iPhone-SE-3rd-generation iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | ax5 |
|---|---|
| `new-page-edit-home: swipe --start-x 187 --start-y 420 --end-x 187 --end-y 120 --duration 0.5; swipe --start-x 187 --start-y 420 --end-x 187 --end-y 120 --duration 0.5; swipe --start-x 187 --start-y 420 --end-x 187 --end-y 120 --duration 0.5` | ![](ax5/new-page-edit-home-swipe-start-x-187-start-y-420-end-x-187-e/screen.png) **a step failed: the picture is not after it** (steps.txt) |
| `new-page-sleep: swipe --start-x 187 --start-y 420 --end-x 187 --end-y 120 --duration 0.5` | ![](ax5/new-page-sleep-swipe-start-x-187-start-y-420-end-x-187-end-y/screen.png) **a step failed: the picture is not after it** (steps.txt) |

Job 20261230T134719Z-df247cae.
