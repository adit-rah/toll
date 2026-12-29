# Renders

Commit `c09b398` · 2026-12-29 18:08 UTC · Xcode 26.6 · iPhone-15 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 | dark | dark-ax5 |
|---|---|---|---|---|
| `new-page-always-open` | ![](light/new-page-always-open/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](ax5/new-page-always-open/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](dark/new-page-always-open/screen.png) | ![](dark-ax5/new-page-always-open/screen.png) |
| `new-page-friends` | ![](light/new-page-friends/screen.png) | ![](ax5/new-page-friends/screen.png) | ![](dark/new-page-friends/screen.png) | ![](dark-ax5/new-page-friends/screen.png) |
| `new-page-setup-found` | ![](light/new-page-setup-found/screen.png) | ![](ax5/new-page-setup-found/screen.png) | ![](dark/new-page-setup-found/screen.png) | ![](dark-ax5/new-page-setup-found/screen.png) |
| `new-page-setup-weekends` | ![](light/new-page-setup-weekends/screen.png) | ![](ax5/new-page-setup-weekends/screen.png) | ![](dark/new-page-setup-weekends/screen.png) | ![](dark-ax5/new-page-setup-weekends/screen.png) |
| `new-page-setup-bed` | ![](light/new-page-setup-bed/screen.png) | ![](ax5/new-page-setup-bed/screen.png) | ![](dark/new-page-setup-bed/screen.png) | ![](dark-ax5/new-page-setup-bed/screen.png) |
| `new-page-setup-day` | ![](light/new-page-setup-day/screen.png) | ![](ax5/new-page-setup-day/screen.png) | ![](dark/new-page-setup-day/screen.png) | ![](dark-ax5/new-page-setup-day/screen.png) |
| `new-page-setup-times` | ![](light/new-page-setup-times/screen.png) | ![](ax5/new-page-setup-times/screen.png) | ![](dark/new-page-setup-times/screen.png) | ![](dark-ax5/new-page-setup-times/screen.png) |
| `new-page-setup-lock-times` | ![](light/new-page-setup-lock-times/screen.png) | ![](ax5/new-page-setup-lock-times/screen.png) | ![](dark/new-page-setup-lock-times/screen.png) | ![](dark-ax5/new-page-setup-lock-times/screen.png) |
| `new-page-setup-widget` | ![](light/new-page-setup-widget/screen.png) | ![](ax5/new-page-setup-widget/screen.png) | ![](dark/new-page-setup-widget/screen.png) | ![](dark-ax5/new-page-setup-widget/screen.png) |
| `new-page-setup-widget-steps` | ![](light/new-page-setup-widget-steps/screen.png) | ![](ax5/new-page-setup-widget-steps/screen.png) | ![](dark/new-page-setup-widget-steps/screen.png) | ![](dark-ax5/new-page-setup-widget-steps/screen.png) |
| `new-page-setup-apps` | ![](light/new-page-setup-apps/screen.png) | ![](ax5/new-page-setup-apps/screen.png) | ![](dark/new-page-setup-apps/screen.png) | ![](dark-ax5/new-page-setup-apps/screen.png) |
