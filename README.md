# Renders

Commit `f0be75d` · 2026-12-29 00:31 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-edit-home` | ![](light/new-page-edit-home/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](ax5/new-page-edit-home/screen.png) |
| `new-page-tonight+test-on+slept: wait 1` | ![](light/new-page-tonight-test-on-slept-wait-1/screen.png) | ![](ax5/new-page-tonight-test-on-slept-wait-1/screen.png) |
| `new-page-tonight+test-on: gesture scroll-down` | ![](light/new-page-tonight-test-on-gesture-scroll-down/screen.png) | ![](ax5/new-page-tonight-test-on-gesture-scroll-down/screen.png) |
