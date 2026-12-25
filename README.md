# Renders

Commit `ca682465` · 2026-12-25 20:49 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light |
|---|---|
| `real: wait 12; tap --label "Get started" --wait-timeout 8; tap --label "Enter my times" --wait-timeout 8; tap --label "Use these times" --wait-timeout 8; tap --label "Lock my apps, nothing else" --wait-timeout 8; tap --label "Use just the lock" --wait-timeout 8; tap --label "Continue" --wait-timeout 8; tap --label "Continue without locking" --wait-timeout 8; tap --label "Start without locking" --wait-timeout 8; tap --label "Use Rooftops" --wait-timeout 8; tap --label "Skip for now" --wait-timeout 8; relaunch` | ![](light/real-wait-12-tap-label-Get-started-wait-timeout-8-tap-label-/screen.png) |

Job 20261225T204145Z-6507e50a.
