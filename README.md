# Renders

Commit `75db401df` · 2026-12-31 12:01 UTC · Xcode 27.2 · iPhone-15 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-widget-awake` | ![](light/new-widget-awake/screen.png) | ![](ax5/new-widget-awake/screen.png) |
| `new-widget-evening` | ![](light/new-widget-evening/screen.png) | ![](ax5/new-widget-evening/screen.png) |
| `new-widget-off` | ![](light/new-widget-off/screen.png) | ![](ax5/new-widget-off/screen.png) |

Job 20261231T115241Z-3d916aa2.
