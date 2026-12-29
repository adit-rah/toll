# Renders

Commit `ca93ac6` · 2026-12-29 23:00 UTC · Xcode 26.6 · iPhone-15 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | ax5 |
|---|---|
| `new-page-setup-window: swipe --start-x 200 --start-y 600 --end-x 200 --end-y 100 --duration 0.15; swipe --start-x 200 --start-y 600 --end-x 200 --end-y 100 --duration 0.15; swipe --start-x 200 --start-y 600 --end-x 200 --end-y 250 --duration 0.3` | ![](ax5/new-page-setup-window-swipe-start-x-200-start-y-600-end-x-20/screen.png) |
