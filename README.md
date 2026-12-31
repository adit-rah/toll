# Renders

Commit `d8dfd76d9` · 2026-12-31 12:34 UTC · Xcode 27.2 · iPhone-SE-3rd-generation iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light |
|---|---|
| `new-page-setup+new` | ![](light/new-page-setup-new/screen.png) |
| `new-page-setup-window` | ![](light/new-page-setup-window/screen.png) |
| `new-page-setup-keeps-up+new: tap --label "I lose track of time on my phone"; tap --label "It’s my only free time"` | ![](light/new-page-setup-keeps-up-new-tap-label-I-lose-track-of-time-o/screen.png) |
| `new-page-setup-times` | ![](light/new-page-setup-times/screen.png) |
| `new-page-setup-found` | ![](light/new-page-setup-found/screen.png) |
| `new-page-setup-lock-times+asleep-2330` | ![](light/new-page-setup-lock-times-asleep-2330/screen.png) |
| `new-page-setup-apps` | ![](light/new-page-setup-apps/screen.png) |
| `new-page-setup-apps+screen-time` | ![](light/new-page-setup-apps-screen-time/screen.png) |
| `new-page-setup-plan` | ![](light/new-page-setup-plan/screen.png) |
| `new-page-health-signs: tap --label "I snore loudly"; tap --label "Continue"` | ![](light/new-page-health-signs-tap-label-I-snore-loudly-tap-label-Con/screen.png) |

Job 20261231T122119Z-7a3202b8.
