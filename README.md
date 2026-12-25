# Renders

Commit `5b8bb18` · 2026-12-25 13:44 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt.

| Scenario | light |
|---|---|
| `new-unlock: tap --label "It's urgent" --wait-timeout 5` | ![](light/new-unlock-tap-label-It-s-urgent-wait-timeout-5/screen.png) |
| `new-cantsleep: wait 35; tap --label "Play something to listen to" --wait-timeout 5` | ![](light/new-cantsleep-wait-35-tap-label-Play-something-to-listen-to-/screen.png) |
| `new-list: tap --label "Is my iPhone" --wait-timeout 5` | ![](light/new-list-tap-label-Is-my-iPhone-wait-timeout-5/screen.png) **a step failed: the picture is not after it** (steps.txt) |
| `new-keeps` | ![](light/new-keeps/screen.png) |
