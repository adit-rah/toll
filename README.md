# Renders

Commit `655f05d` · 2026-12-25 23:23 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-tonight+loses-track+1820` | ![](light/new-page-tonight-loses-track-1820/screen.png) | ![](ax5/new-page-tonight-loses-track-1820/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) |
| `new-page-tonight+loses-track+locked` | ![](light/new-page-tonight-loses-track-locked/screen.png) | ![](ax5/new-page-tonight-loses-track-locked/screen.png) |
| `new-page-locked-apps+loses-track+1820` | ![](light/new-page-locked-apps-loses-track-1820/screen.png) | ![](ax5/new-page-locked-apps-loses-track-1820/screen.png) |
