# Renders

Commit `5e601c6` · 2026-12-25 18:21 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-window-rain-2030` | ![](light/new-window-rain-2030/screen.png) | ![](ax5/new-window-rain-2030/screen.png) |
| `new-window-more` | ![](light/new-window-more/screen.png) | ![](ax5/new-window-more/screen.png) |
| `new-window-widgets` | ![](light/new-window-widgets/screen.png) | ![](ax5/new-window-widgets/screen.png) |
| `new-parts5` | ![](light/new-parts5/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](ax5/new-parts5/screen.png) |
