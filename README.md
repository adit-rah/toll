# Renders

Commit `33d9e0a8` · 2026-12-26 00:16 UTC · Xcode 27.2 · iPhone-SE-3rd-generation iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-windows` | ![](light/new-page-windows/screen.png) | ![](ax5/new-page-windows/screen.png) |
| `new-page-windows: tap --label "Mountain lake"` | ![](light/new-page-windows-tap-label-Mountain-lake/screen.png) **a step failed: the picture is not after it** (steps.txt) | ![](ax5/new-page-windows-tap-label-Mountain-lake/screen.png) **a step failed: the picture is not after it** (steps.txt) |
| `new-page-windows: gesture scroll-down` | ![](light/new-page-windows-gesture-scroll-down/screen.png) | ![](ax5/new-page-windows-gesture-scroll-down/screen.png) |
| `new-page-windows: gesture scroll-down; gesture scroll-down; tap --label "Every window"` | ![](light/new-page-windows-gesture-scroll-down-gesture-scroll-down-tap/screen.png) **a step failed: the picture is not after it** (steps.txt) | ![](ax5/new-page-windows-gesture-scroll-down-gesture-scroll-down-tap/screen.png) **a step failed: the picture is not after it** (steps.txt) |
| `new-page-freeWindow` | ![](light/new-page-freeWindow/screen.png) | ![](ax5/new-page-freeWindow/screen.png) |

Job 20261226T000848Z-16e11502.
