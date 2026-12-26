# Renders

Commit `3c0e4560` · 2026-12-26 05:27 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-sleep+test-free` | ![](light/new-page-sleep-test-free/screen.png) | ![](ax5/new-page-sleep-test-free/screen.png) |
| `new-page-sleep+test-on` | ![](light/new-page-sleep-test-on/screen.png) | ![](ax5/new-page-sleep-test-on/screen.png) |
| `new-page-night-lock` | ![](light/new-page-night-lock/screen.png) | ![](ax5/new-page-night-lock/screen.png) |

Job 20261226T033423Z-26d3e8fc.
