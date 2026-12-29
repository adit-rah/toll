# Renders

Commit `57da9e7e` · 2026-12-29 04:15 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-doctor-notes+notes-lines+1800: tap -x 350 -y 315; tap -x 350 -y 388` | ![](light/new-page-doctor-notes-notes-lines-1800-tap-x-350-y-315-tap-x/screen.png) | ![](ax5/new-page-doctor-notes-notes-lines-1800-tap-x-350-y-315-tap-x/screen.png) |

Job 20261229T041059Z-f3821bb9.
