# Renders

Commit `e1e9f1c10` · 2026-12-31 12:55 UTC · Xcode 27.2 · iPhone-SE-3rd-generation iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-setup-plan` | ![](light/new-page-setup-plan/screen.png) | ![](ax5/new-page-setup-plan/screen.png) |
| `new-page-health-signs: tap --label "I snore loudly"` | ![](light/new-page-health-signs-tap-label-I-snore-loudly/screen.png) | ![](ax5/new-page-health-signs-tap-label-I-snore-loudly/screen.png) **a step failed: the picture is not after it** (steps.txt) |
| `new-page-setup-lock-times+asleep-2330` | ![](light/new-page-setup-lock-times-asleep-2330/screen.png) | ![](ax5/new-page-setup-lock-times-asleep-2330/screen.png) |
| `new-page-night-lock+later-weekends` | ![](light/new-page-night-lock-later-weekends/screen.png) | ![](ax5/new-page-night-lock-later-weekends/screen.png) |
| `new-page-always-open` | ![](light/new-page-always-open/screen.png) | ![](ax5/new-page-always-open/screen.png) |
| `new-page-friend+named+2015` | ![](light/new-page-friend-named-2015/screen.png) | ![](ax5/new-page-friend-named-2015/screen.png) |
| `new-page-sunday-next+on-1220+2015+week-wants-more+offer-earlier` | ![](light/new-page-sunday-next-on-1220-2015-week-wants-more-offer-earl/screen.png) | ![](ax5/new-page-sunday-next-on-1220-2015-week-wants-more-offer-earl/screen.png) |
| `new-page-cant-sleep+0114+locked` | ![](light/new-page-cant-sleep-0114-locked/screen.png) | ![](ax5/new-page-cant-sleep-0114-locked/screen.png) |
| `new-page-help` | ![](light/new-page-help/screen.png) | ![](ax5/new-page-help/screen.png) |

Job 20261231T124326Z-225de74d.
