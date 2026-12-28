# Renders

Commit `f879760` · 2026-12-28 23:19 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-ask-kept+asks-kept` | ![](light/new-page-ask-kept-asks-kept/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](ax5/new-page-ask-kept-asks-kept/screen.png) |
| `new-page-ask-saturday` | ![](light/new-page-ask-saturday/screen.png) | ![](ax5/new-page-ask-saturday/screen.png) |
| `new-page-ask-leave-open+asks-leave-open` | ![](light/new-page-ask-leave-open-asks-leave-open/screen.png) | ![](ax5/new-page-ask-leave-open-asks-leave-open/screen.png) |
| `new-page-how-slept+morning` | ![](light/new-page-how-slept-morning/screen.png) | ![](ax5/new-page-how-slept-morning/screen.png) |
| `new-page-setup+new` | ![](light/new-page-setup-new/screen.png) | ![](ax5/new-page-setup-new/screen.png) |
| `new-page-setup-bed+new` | ![](light/new-page-setup-bed-new/screen.png) | ![](ax5/new-page-setup-bed-new/screen.png) |
| `new-page-setup-window+new` | ![](light/new-page-setup-window-new/screen.png) | ![](ax5/new-page-setup-window-new/screen.png) |
| `new-page-health-check` | ![](light/new-page-health-check/screen.png) | ![](ax5/new-page-health-check/screen.png) |
