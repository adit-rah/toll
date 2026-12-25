# Renders

Commit `eded7d9e` · 2026-12-25 19:54 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-ask-saturday+friday+1820+alarm: tap --label "8:00 am, An extra hour"; wait 2` | ![](light/new-page-ask-saturday-friday-1820-alarm-tap-label-8-00-am-An/screen.png) | ![](ax5/new-page-ask-saturday-friday-1820-alarm-tap-label-8-00-am-An/screen.png) |

Job 20261225T195107Z-6c48825d.
