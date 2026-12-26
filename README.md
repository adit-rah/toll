# Renders

Commit `db889c2` · 2026-12-26 13:49 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-tonight+file-lost` | ![](light/new-page-tonight-file-lost/screen.png) | ![](ax5/new-page-tonight-file-lost/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) |
| `new-page-pick-up+long-ago` | ![](light/new-page-pick-up-long-ago/screen.png) | ![](ax5/new-page-pick-up-long-ago/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) |
