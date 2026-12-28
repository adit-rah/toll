# Renders

Commit `259c881` · 2026-12-28 22:05 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-tonight+skipped+alarm` | ![](light/new-page-tonight-skipped-alarm/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](ax5/new-page-tonight-skipped-alarm/screen.png) |
