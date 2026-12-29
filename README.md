# Renders

Commit `57da9e7` · 2026-12-29 04:11 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-sunday+nights-week` | ![](light/new-page-sunday-nights-week/screen.png) | ![](ax5/new-page-sunday-nights-week/screen.png) |
| `new-page-sunday+nights-five` | ![](light/new-page-sunday-nights-five/screen.png) | ![](ax5/new-page-sunday-nights-five/screen.png) |
| `new-page-sunday+nights-quiet` | ![](light/new-page-sunday-nights-quiet/screen.png) | ![](ax5/new-page-sunday-nights-quiet/screen.png) |
| `new-page-sleep+nights-quiet` | ![](light/new-page-sleep-nights-quiet/screen.png) | ![](ax5/new-page-sleep-nights-quiet/screen.png) |
| `new-page-sunday-unlocks+asks-unlocked` | ![](light/new-page-sunday-unlocks-asks-unlocked/screen.png) | ![](ax5/new-page-sunday-unlocks-asks-unlocked/screen.png) |
| `new-page-doctor-notes+notes-lines` | ![](light/new-page-doctor-notes-notes-lines/screen.png) | ![](ax5/new-page-doctor-notes-notes-lines/screen.png) |
| `new-page-doctor-notes+notes-lines+late: tap --label "Usually falls asleep"; tap --label "Unlocked apps after 3:00 am"` | ![](light/new-page-doctor-notes-notes-lines-late-tap-label-Usually-fal/screen.png) **a step failed: the picture is not after it** (steps.txt) | ![](ax5/new-page-doctor-notes-notes-lines-late-tap-label-Usually-fal/screen.png) **a step failed: the picture is not after it** (steps.txt) |
