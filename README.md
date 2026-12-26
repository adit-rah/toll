# Renders

Commit `6877c19e` · 2026-12-26 00:18 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-friends+unreachable` | ![](light/new-page-friends-unreachable/screen.png) | ![](ax5/new-page-friends-unreachable/screen.png) |
| `new-page-friends+unreachable+locked+0114` | ![](light/new-page-friends-unreachable-locked-0114/screen.png) | ![](ax5/new-page-friends-unreachable-locked-0114/screen.png) |
| `new-page-invite+unreachable` | ![](light/new-page-invite-unreachable/screen.png) | ![](ax5/new-page-invite-unreachable/screen.png) |
| `new-page-friends-settings+unreachable` | ![](light/new-page-friends-settings-unreachable/screen.png) | ![](ax5/new-page-friends-settings-unreachable/screen.png) |
| `new-page-friend+unreachable` | ![](light/new-page-friend-unreachable/screen.png) | ![](ax5/new-page-friend-unreachable/screen.png) |
| `new-page-friends+busy` | ![](light/new-page-friends-busy/screen.png) | ![](ax5/new-page-friends-busy/screen.png) |

Job 20261226T001421Z-4d86acd4.
