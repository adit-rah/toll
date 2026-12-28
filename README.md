# Renders

Commit `7422ef75` · 2026-12-28 19:46 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-locked-apps` | ![](light/new-page-locked-apps/screen.png) | ![](ax5/new-page-locked-apps/screen.png) |
| `new-page-daytime-lock-max` | ![](light/new-page-daytime-lock-max/screen.png) | ![](ax5/new-page-daytime-lock-max/screen.png) |
| `new-page-tonight+1400+daytime` | ![](light/new-page-tonight-1400-daytime/screen.png) | ![](ax5/new-page-tonight-1400-daytime/screen.png) |

Job 20261228T194113Z-8a4e6ad3.
