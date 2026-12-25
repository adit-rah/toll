# Renders

Commit `182f38b` · 2026-12-25 20:09 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | bold |
|---|---|---|
| `new-home` | ![](light/new-home/screen.png) | ![](bold/new-home/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) |
| `new-keeps` | ![](light/new-keeps/screen.png) | ![](bold/new-keeps/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) |
| `new-plan` | ![](light/new-plan/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](bold/new-plan/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) |
| `new-locked` | ![](light/new-locked/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](bold/new-locked/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) |
