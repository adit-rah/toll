# Renders

Commit `33998427` · 2026-12-25 22:04 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-plan-for-today+0800: tap --label "Show this on my Home Screen"; wait 2` | ![](light/new-page-plan-for-today-0800-tap-label-Show-this-on-my-Home-/screen.png) | ![](ax5/new-page-plan-for-today-0800-tap-label-Show-this-on-my-Home-/screen.png) |
| `new-page-ask-saturday+friday+0700+alarm: tap --label "8:00 am, An extra hour"; wait 2` | ![](light/new-page-ask-saturday-friday-0700-alarm-tap-label-8-00-am-An/screen.png) **a step failed: the picture is not after it** (steps.txt) | ![](ax5/new-page-ask-saturday-friday-0700-alarm-tap-label-8-00-am-An/screen.png) **a step failed: the picture is not after it** (steps.txt) |

Job 20261225T215124Z-2508cde9.
