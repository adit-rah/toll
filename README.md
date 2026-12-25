# Renders

Commit `35a15f0` · 2026-12-25 15:03 UTC · Xcode 26.6 · iPhone-SE-3rd-generation iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-cant-sleep+0114+locked: tap --label "Play something to listen to" --wait-timeout 5` | ![](light/new-page-cant-sleep-0114-locked-tap-label-Play-something-to-/screen.png) | **failed: the screen stayed blank** **a step failed: the picture is not after it** (steps.txt) |
| `new-page-help+0114+locked` | **failed: the screen stayed blank** | **failed: the screen stayed blank** |
| `new-page-help+far-friend+0114+locked` | **failed: the screen stayed blank** | **failed: the screen stayed blank** |
| `new-page-cant-sleep+0114+locked` | **failed: the screen stayed blank** | **failed: the screen stayed blank** |
| `new-page-unlock-wait+0114+waiting` | **failed: the screen stayed blank** | **failed: the screen stayed blank** |
