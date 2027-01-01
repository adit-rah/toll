# Renders

Commit `db4d7a111` · 2027-01-01 02:43 UTC · Xcode 27.2 · iPhone-SE-3rd-generation iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | ax5 |
|---|---|
| `new-page-setup+new: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-setup-new-swipe-start-x-180-start-y-480-end-x-180-e/screen.png) |
| `new-page-setup-window: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-setup-window-swipe-start-x-180-start-y-480-end-x-18/screen.png) |
| `new-page-setup-keeps-up+new: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-setup-keeps-up-new-swipe-start-x-180-start-y-480-en/screen.png) |
| `new-page-setup-times: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-setup-times-swipe-start-x-180-start-y-480-end-x-180/screen.png) |
| `new-page-setup-found: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-setup-found-swipe-start-x-180-start-y-480-end-x-180/screen.png) |
| `new-page-setup-lock-times+asleep-2330: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-setup-lock-times-asleep-2330-swipe-start-x-180-star/screen.png) |
| `new-page-setup-apps: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-setup-apps-swipe-start-x-180-start-y-480-end-x-180-/screen.png) |
| `new-page-setup-apps+screen-time: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-setup-apps-screen-time-swipe-start-x-180-start-y-48/screen.png) |
| `new-page-tonight+2150: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-tonight-2150-swipe-start-x-180-start-y-480-end-x-18/screen.png) |
| `new-page-tonight+2245: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-tonight-2245-swipe-start-x-180-start-y-480-end-x-18/screen.png) |
| `new-page-tonight+0630+locked: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-tonight-0630-locked-swipe-start-x-180-start-y-480-e/screen.png) |
| `new-page-tonight+2015+just-lock: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-tonight-2015-just-lock-swipe-start-x-180-start-y-48/screen.png) |
| `new-page-lock-now+2015: swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15; swipe --start-x 180 --start-y 480 --end-x 180 --end-y 120 --duration 0.15` | ![](ax5/new-page-lock-now-2015-swipe-start-x-180-start-y-480-end-x-1/screen.png) |

Job 20270101T022449Z-9160e6da.
