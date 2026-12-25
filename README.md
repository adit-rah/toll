# Renders

Commit `d26e466` · 2026-12-25 15:25 UTC · Xcode 26.6 · iPhone-17 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-your-mornings+weekend-shifter+0900` | ![](light/new-page-your-mornings-weekend-shifter-0900/screen.png) | ![](ax5/new-page-your-mornings-weekend-shifter-0900/screen.png) |
| `new-page-alarm-time+0900` | ![](light/new-page-alarm-time-0900/screen.png) | ![](ax5/new-page-alarm-time-0900/screen.png) |
| `new-page-alarm-another-time+0900` | ![](light/new-page-alarm-another-time-0900/screen.png) | ![](ax5/new-page-alarm-another-time-0900/screen.png) |
| `new-page-alarm-time+0900: tap --label "7:00\u00A0am every day, The same every day"; wait 2` | ![](light/new-page-alarm-time-0900-tap-label-7-00-u00A0am-every-day-Th/screen.png) **a step failed: the picture is not after it** (steps.txt) | ![](ax5/new-page-alarm-time-0900-tap-label-7-00-u00A0am-every-day-Th/screen.png) **a step failed: the picture is not after it** (steps.txt) |
| `new-page-alarm-time+0900+no-alarms: tap --label "7:00\u00A0am every day, The same every day"; wait 2` | ![](light/new-page-alarm-time-0900-no-alarms-tap-label-7-00-u00A0am-ev/screen.png) **a step failed: the picture is not after it** (steps.txt) | ![](ax5/new-page-alarm-time-0900-no-alarms-tap-label-7-00-u00A0am-ev/screen.png) **a step failed: the picture is not after it** (steps.txt) |
| `new-page-ask-saturday+friday+1820` | ![](light/new-page-ask-saturday-friday-1820/screen.png) | ![](ax5/new-page-ask-saturday-friday-1820/screen.png) |
| `new-page-how-slept+0730` | ![](light/new-page-how-slept-0730/screen.png) | ![](ax5/new-page-how-slept-0730/screen.png) |
| `new-page-plan-for-today+0800+health-no` | ![](light/new-page-plan-for-today-0800-health-no/screen.png) | ![](ax5/new-page-plan-for-today-0800-health-no/screen.png) |
| `new-page-plan-for-today+0800+insomnia` | ![](light/new-page-plan-for-today-0800-insomnia/screen.png) | ![](ax5/new-page-plan-for-today-0800-insomnia/screen.png) |
| `new-page-nap+1320+health-no` | ![](light/new-page-nap-1320-health-no/screen.png) | ![](ax5/new-page-nap-1320-health-no/screen.png) |
| `new-page-nap+1320+health-no+sleepy: tap --label "Start the 20‑minute alarm"; wait 2` | ![](light/new-page-nap-1320-health-no-sleepy-tap-label-Start-the-20-mi/screen.png) **a step failed: the picture is not after it** (steps.txt) | ![](ax5/new-page-nap-1320-health-no-sleepy-tap-label-Start-the-20-mi/screen.png) **a step failed: the picture is not after it** (steps.txt) |
| `new-page-nap+1320+health-no+no-alarms` | ![](light/new-page-nap-1320-health-no-no-alarms/screen.png) | ![](ax5/new-page-nap-1320-health-no-no-alarms/screen.png) |
| `new-page-sleepy-by-day+1820+sleepy` | ![](light/new-page-sleepy-by-day-1820-sleepy/screen.png) | ![](ax5/new-page-sleepy-by-day-1820-sleepy/screen.png) |
| `new-page-alarm-time+0114+locked` | ![](light/new-page-alarm-time-0114-locked/screen.png) | ![](ax5/new-page-alarm-time-0114-locked/screen.png) |
| `new-page-plan-for-today+0114+locked` | ![](light/new-page-plan-for-today-0114-locked/screen.png) | ![](ax5/new-page-plan-for-today-0114-locked/screen.png) |
