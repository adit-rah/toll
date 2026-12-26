# Renders

Commit `b7b16f72` · 2026-12-26 09:39 UTC · Xcode 27.2 · iPhone-SE-3rd-generation iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | ax5 |
|---|---|
| `new-page-windows: swipe --start-x 200 --start-y 600 --end-x 200 --end-y 100 --duration 0.15; wait 1; swipe --start-x 200 --start-y 600 --end-x 200 --end-y 100 --duration 0.15; wait 2; tap -x 187 -y 285` | ![](ax5/new-page-windows-swipe-start-x-200-start-y-600-end-x-200-end/screen.png) |

Job 20261226T093837Z-d1d75447.
