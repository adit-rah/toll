# Renders

Commit `4067a89c` · 2026-12-25 22:56 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-windows` | ![](light/new-page-windows/screen.png) | ![](ax5/new-page-windows/screen.png) |
| `new-page-window-view` | ![](light/new-page-window-view/screen.png) | ![](ax5/new-page-window-view/screen.png) |
| `new-page-window-every` | ![](light/new-page-window-every/screen.png) | ![](ax5/new-page-window-every/screen.png) |
| `new-page-freeWindow` | ![](light/new-page-freeWindow/screen.png) | ![](ax5/new-page-freeWindow/screen.png) |
| `new-page-windows-restored` | ![](light/new-page-windows-restored/screen.png) | ![](ax5/new-page-windows-restored/screen.png) |
| `new-page-windows+2240` | ![](light/new-page-windows-2240/screen.png) | ![](ax5/new-page-windows-2240/screen.png) |

Job 20261225T225409Z-3e13cdf1.
