# Renders

Commit `5037556` · 2026-12-26 00:02 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-sunday+night-owl+1200` | ![](light/new-page-sunday-night-owl-1200/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](ax5/new-page-sunday-night-owl-1200/screen.png) |
