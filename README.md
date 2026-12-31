# Renders

Commit `a7e2f7a` · 2026-12-31 14:30 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-widget-evening` | ![](light/new-widget-evening/screen.png) | ![](ax5/new-widget-evening/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) |
| `new-widget-evening-wide` | ![](light/new-widget-evening-wide/screen.png) | ![](ax5/new-widget-evening-wide/screen.png) |
| `new-widget-morning` | ![](light/new-widget-morning/screen.png) | ![](ax5/new-widget-morning/screen.png) |
| `new-widget-undo` | ![](light/new-widget-undo/screen.png) | ![](ax5/new-widget-undo/screen.png) |
| `new-widget-outside` | ![](light/new-widget-outside/screen.png) | ![](ax5/new-widget-outside/screen.png) |
| `new-widget-slept` | ![](light/new-widget-slept/screen.png) | ![](ax5/new-widget-slept/screen.png) |
| `new-widget-evening-rain` | ![](light/new-widget-evening-rain/screen.png) | ![](ax5/new-widget-evening-rain/screen.png) |
| `new-widget-morning-rain` | ![](light/new-widget-morning-rain/screen.png) | ![](ax5/new-widget-morning-rain/screen.png) |
