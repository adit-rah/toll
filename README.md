# Renders

Commit `4009622` · 2026-12-26 03:24 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-start-early+loses-track+1300: tap --label "Monday"; wait 3; tap --label "Set those times" --wait-timeout 8` | ![](light/new-page-start-early-loses-track-1300-tap-label-Monday-wait-/screen.png) | ![](ax5/new-page-start-early-loses-track-1300-tap-label-Monday-wait-/screen.png) |
