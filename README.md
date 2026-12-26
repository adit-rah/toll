# Renders

Commit `e2cb8b3f` · 2026-12-26 14:09 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-tonight+file-lost` | ![](light/new-page-tonight-file-lost/screen.png) | ![](ax5/new-page-tonight-file-lost/screen.png) |
| `new-page-tonight+file-lost: swipe --start-x 200 --start-y 600 --end-x 200 --end-y 100 --duration 0.2; wait 2` | ![](light/new-page-tonight-file-lost-swipe-start-x-200-start-y-600-end/screen.png) | ![](ax5/new-page-tonight-file-lost-swipe-start-x-200-start-y-600-end/screen.png) |
| `new-page-pick-up+long-ago` | ![](light/new-page-pick-up-long-ago/screen.png) | ![](ax5/new-page-pick-up-long-ago/screen.png) |
| `new-page-health-signs` | ![](light/new-page-health-signs/screen.png) | ![](ax5/new-page-health-signs/screen.png) |
| `new-page-sleepy-by-day` | ![](light/new-page-sleepy-by-day/screen.png) | ![](ax5/new-page-sleepy-by-day/screen.png) |
| `new-page-see-a-doctor` | ![](light/new-page-see-a-doctor/screen.png) | ![](ax5/new-page-see-a-doctor/screen.png) |

Job 20261226T140629Z-acc67caa.
