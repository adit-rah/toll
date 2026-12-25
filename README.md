# Renders

Commit `eeb517d` · 2026-12-25 15:49 UTC · Xcode 26.6 · iPhone-SE-3rd-generation iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-help+0114+locked` | ![](light/new-page-help-0114-locked/screen.png) | ![](ax5/new-page-help-0114-locked/screen.png) |
| `new-page-cant-sleep+0114+locked` | ![](light/new-page-cant-sleep-0114-locked/screen.png) | ![](ax5/new-page-cant-sleep-0114-locked/screen.png) |
| `new-page-unlock-wait+0114+waiting` | ![](light/new-page-unlock-wait-0114-waiting/screen.png) | ![](ax5/new-page-unlock-wait-0114-waiting/screen.png) |
| `new-page-help` | ![](light/new-page-help/screen.png) | ![](ax5/new-page-help/screen.png) |
| `new-page-cant-sleep` | ![](light/new-page-cant-sleep/screen.png) | ![](ax5/new-page-cant-sleep/screen.png) |
