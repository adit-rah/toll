# Renders

Commit `f34205f` · 2026-12-29 00:42 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-tonight+test-on: swipe --start-x 200 --start-y 600 --end-x 200 --end-y 150 --duration 0.15; swipe --start-x 200 --start-y 600 --end-x 200 --end-y 150 --duration 0.15` | ![](light/new-page-tonight-test-on-swipe-start-x-200-start-y-600-end-x/screen.png) | ![](ax5/new-page-tonight-test-on-swipe-start-x-200-start-y-600-end-x/screen.png) |
