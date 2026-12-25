# Renders

Commit `86a8d53` · 2026-12-25 21:11 UTC · Xcode 26.6 · iPhone-SE-3rd-generation iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | ax5 | light |
|---|---|---|
| `new-page-your-plan+1300` | ![](ax5/new-page-your-plan-1300/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](light/new-page-your-plan-1300/screen.png) |
| `new-page-your-plan+1300+broken` | ![](ax5/new-page-your-plan-1300-broken/screen.png) | ![](light/new-page-your-plan-1300-broken/screen.png) |
| `new-page-unlock+locked` | ![](ax5/new-page-unlock-locked/screen.png) | ![](light/new-page-unlock-locked/screen.png) |
| `new-page-cant-sleep+locked` | ![](ax5/new-page-cant-sleep-locked/screen.png) | ![](light/new-page-cant-sleep-locked/screen.png) |
| `new-page-tonight` | ![](ax5/new-page-tonight/screen.png) | ![](light/new-page-tonight/screen.png) |
| `new-page-your-plan+1300: swipe --start-x 200 --start-y 500 --end-x 200 --end-y 250 --duration 2; wait 1` | ![](ax5/new-page-your-plan-1300-swipe-start-x-200-start-y-500-end-x-/screen.png) | ![](light/new-page-your-plan-1300-swipe-start-x-200-start-y-500-end-x-/screen.png) |
