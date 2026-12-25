# Renders

Commit `73f27f36` · 2026-12-25 22:02 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-friend+2130` | ![](light/new-page-friend-2130/screen.png) | ![](ax5/new-page-friend-2130/screen.png) |
| `new-page-friends+1400+hung` | ![](light/new-page-friends-1400-hung/screen.png) | ![](ax5/new-page-friends-1400-hung/screen.png) |
| `new-page-window-given+1400+busy` | ![](light/new-page-window-given-1400-busy/screen.png) | ![](ax5/new-page-window-given-1400-busy/screen.png) |
| `new-page-turn-in-ask+2130+busy` | ![](light/new-page-turn-in-ask-2130-busy/screen.png) | ![](ax5/new-page-turn-in-ask-2130-busy/screen.png) |
| `new-page-go-to-bed+2130+busy` | ![](light/new-page-go-to-bed-2130-busy/screen.png) | ![](ax5/new-page-go-to-bed-2130-busy/screen.png) |
| `new-page-go-to-bed+2130+busy+health-yes` | ![](light/new-page-go-to-bed-2130-busy-health-yes/screen.png) | ![](ax5/new-page-go-to-bed-2130-busy-health-yes/screen.png) |

Job 20261225T214932Z-bed5ee63.
