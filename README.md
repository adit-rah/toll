# Renders

Commit `89717c7` · 2026-12-25 16:45 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-home` | ![](light/new-home/screen.png) | ![](ax5/new-home/screen.png) |
| `new-locked` | ![](light/new-locked/screen.png) | ![](ax5/new-locked/screen.png) |
| `new-friends` | ![](light/new-friends/screen.png) | ![](ax5/new-friends/screen.png) |
| `new-cantsleep` | ![](light/new-cantsleep/screen.png) | ![](ax5/new-cantsleep/screen.png) |
| `new-window-roofs-2340` | ![](light/new-window-roofs-2340/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](ax5/new-window-roofs-2340/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) |
| `new-type` | ![](light/new-type/screen.png) | ![](ax5/new-type/screen.png) |
| `motion new-unlock: tap --label "It's urgent"` | ![](light/motion-new-unlock-tap-label-It-s-urgent/screen.png) [motion](light/motion-new-unlock-tap-label-It-s-urgent/motion.mp4) | ![](ax5/motion-new-unlock-tap-label-It-s-urgent/screen.png) [motion](ax5/motion-new-unlock-tap-label-It-s-urgent/motion.mp4) |
