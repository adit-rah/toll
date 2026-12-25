# Renders

Commit `42bee75` · 2026-12-25 21:26 UTC · Xcode 26.6 · iPhone-SE-3rd-generation iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | ax5 | light-bold |
|---|---|---|
| `new-page-unlock+locked: swipe --start-x 200 --start-y 600 --end-x 200 --end-y 120 --duration 1; swipe --start-x 200 --start-y 600 --end-x 200 --end-y 120 --duration 1; wait 1` | ![](ax5/new-page-unlock-locked-swipe-start-x-200-start-y-600-end-x-2/screen.png) | ![](light-bold/new-page-unlock-locked-swipe-start-x-200-start-y-600-end-x-2/screen.png) |
| `new-page-unlock+locked: swipe --start-x 200 --start-y 600 --end-x 200 --end-y 120 --duration 1; swipe --start-x 200 --start-y 600 --end-x 200 --end-y 120 --duration 1; wait 1; tap --label "Keep them locked"; wait 2` | ![](ax5/new-page-unlock-locked-swipe-start-x-200-start-y-600-end-x-2/screen.png) | ![](light-bold/new-page-unlock-locked-swipe-start-x-200-start-y-600-end-x-2/screen.png) |
| `new-page-tonight` | ![](ax5/new-page-tonight/screen.png) | ![](light-bold/new-page-tonight/screen.png) |
