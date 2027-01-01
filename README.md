# Renders

Commit `db4d7a111` · 2027-01-01 03:00 UTC · Xcode 27.2 · iPhone-SE-3rd-generation iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | ax5 |
|---|---|
| `new-page-setup-lock-times+asleep-2330: swipe --start-x 180 --start-y 380 --end-x 180 --end-y 90 --duration 0.15; swipe --start-x 180 --start-y 380 --end-x 180 --end-y 90 --duration 0.15; swipe --start-x 180 --start-y 380 --end-x 180 --end-y 90 --duration 0.15; swipe --start-x 180 --start-y 380 --end-x 180 --end-y 90 --duration 0.15` | ![](ax5/new-page-setup-lock-times-asleep-2330-swipe-start-x-180-star/screen.png) |
| `new-page-locked-apps+later-weekends: swipe --start-x 180 --start-y 380 --end-x 180 --end-y 90 --duration 0.15; swipe --start-x 180 --start-y 380 --end-x 180 --end-y 90 --duration 0.15; swipe --start-x 180 --start-y 380 --end-x 180 --end-y 90 --duration 0.15; swipe --start-x 180 --start-y 380 --end-x 180 --end-y 90 --duration 0.15` | ![](ax5/new-page-locked-apps-later-weekends-swipe-start-x-180-start-/screen.png) |

Job 20270101T025725Z-8b0c9aa4.
