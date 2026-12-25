# Renders

Commit `f84f326` · 2026-12-25 18:57 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt.

| Scenario | light | ax5 |
|---|---|---|
| `new-bare` | ![](light/new-bare/screen.png) | ![](ax5/new-bare/screen.png) |
| `new-bare: tap --label "It's urgent"` | ![](light/new-bare-tap-label-It-s-urgent/screen.png) | **failed: the screen stayed blank** **a step failed: the picture is not after it** (steps.txt) |
| `new-bare: tap --label "Share what happened"` | ![](light/new-bare-tap-label-Share-what-happened/screen.png) | ![](ax5/new-bare-tap-label-Share-what-happened/screen.png) |
