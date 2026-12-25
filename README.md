# Renders

Commit `8adc6f1` · 2026-12-25 20:16 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | dark-ax5 |
|---|---|---|
| `new-page-snag+not-saved` | ![](light/new-page-snag-not-saved/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](dark-ax5/new-page-snag-not-saved/screen.png) |
| `new-page-snag+lost` | ![](light/new-page-snag-lost/screen.png) | ![](dark-ax5/new-page-snag-lost/screen.png) |
| `new-page-snag+crashed` | ![](light/new-page-snag-crashed/screen.png) | ![](dark-ax5/new-page-snag-crashed/screen.png) |
| `new-page-what-happened+not-saved` | ![](light/new-page-what-happened-not-saved/screen.png) | ![](dark-ax5/new-page-what-happened-not-saved/screen.png) |
| `new-page-what-happened+crashed` | ![](light/new-page-what-happened-crashed/screen.png) | ![](dark-ax5/new-page-what-happened-crashed/screen.png) |
| `new-page-snag+not-saved+2210+locked` | ![](light/new-page-snag-not-saved-2210-locked/screen.png) | ![](dark-ax5/new-page-snag-not-saved-2210-locked/screen.png) |
