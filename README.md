# Renders

Commit `c10f209a` · 2026-12-25 19:59 UTC · Xcode 27.2 · iPhone-SE-3rd-generation iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | ax5 |
|---|---|
| `new-settings: swipe --start-x 200 --start-y 520 --end-x 200 --end-y 100 --duration 0.5; wait 2; swipe --start-x 200 --start-y 500 --end-x 200 --end-y 130 --duration 2; wait 1; swipe --start-x 200 --start-y 500 --end-x 200 --end-y 130 --duration 2` | ![](ax5/new-settings-swipe-start-x-200-start-y-520-end-x-200-end-y-1/screen.png) |

Job 20261225T195719Z-c4254a5c.
