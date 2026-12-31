# Renders

Commit `0c62062` · 2026-12-31 12:39 UTC · Xcode 26.6 · iPhone-15 iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-tonight+2015` | ![](light/new-page-tonight-2015/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) | ![](ax5/new-page-tonight-2015/screen.png) |
| `new-page-tonight+2150` | ![](light/new-page-tonight-2150/screen.png) | ![](ax5/new-page-tonight-2150/screen.png) |
| `new-page-tonight+2245` | ![](light/new-page-tonight-2245/screen.png) | ![](ax5/new-page-tonight-2245/screen.png) |
| `new-page-tonight+2340+locked` | ![](light/new-page-tonight-2340-locked/screen.png) | ![](ax5/new-page-tonight-2340-locked/screen.png) |
| `new-page-tonight+0630+locked` | ![](light/new-page-tonight-0630-locked/screen.png) | ![](ax5/new-page-tonight-0630-locked/screen.png) |
| `new-page-tonight+0708+slept+review-ready` | ![](light/new-page-tonight-0708-slept-review-ready/screen.png) | ![](ax5/new-page-tonight-0708-slept-review-ready/screen.png) |
| `new-page-tonight+0900+tasks` | ![](light/new-page-tonight-0900-tasks/screen.png) | ![](ax5/new-page-tonight-0900-tasks/screen.png) |
| `new-page-tonight+0800+been-outside` | ![](light/new-page-tonight-0800-been-outside/screen.png) | ![](ax5/new-page-tonight-0800-been-outside/screen.png) |
| `new-page-tonight+1000+full-week` | ![](light/new-page-tonight-1000-full-week/screen.png) | ![](ax5/new-page-tonight-1000-full-week/screen.png) |
| `new-page-tonight+2015+just-lock` | ![](light/new-page-tonight-2015-just-lock/screen.png) | ![](ax5/new-page-tonight-2015-just-lock/screen.png) |
| `new-page-tonight+1400+daytime` | ![](light/new-page-tonight-1400-daytime/screen.png) | ![](ax5/new-page-tonight-1400-daytime/screen.png) |
| `new-page-tonight+2310+early` | ![](light/new-page-tonight-2310-early/screen.png) | ![](ax5/new-page-tonight-2310-early/screen.png) |
| `new-page-tonight+0640+waiting` | ![](light/new-page-tonight-0640-waiting/screen.png) | ![](ax5/new-page-tonight-0640-waiting/screen.png) |
| `new-page-tonight+0114+unlocked` | ![](light/new-page-tonight-0114-unlocked/screen.png) | ![](ax5/new-page-tonight-0114-unlocked/screen.png) |
| `new-page-tonight+2320+due` | ![](light/new-page-tonight-2320-due/screen.png) | ![](ax5/new-page-tonight-2320-due/screen.png) |
| `new-page-tonight+0720+overdue` | ![](light/new-page-tonight-0720-overdue/screen.png) | ![](ax5/new-page-tonight-0720-overdue/screen.png) |
| `new-page-tonight+0720+late` | ![](light/new-page-tonight-0720-late/screen.png) | ![](ax5/new-page-tonight-0720-late/screen.png) |
| `new-page-tonight+2015+skipped` | ![](light/new-page-tonight-2015-skipped/screen.png) | ![](ax5/new-page-tonight-2015-skipped/screen.png) |
| `new-page-tonight+2015+paused` | ![](light/new-page-tonight-2015-paused/screen.png) | ![](ax5/new-page-tonight-2015-paused/screen.png) |
| `new-page-tonight+2015+away` | ![](light/new-page-tonight-2015-away/screen.png) | ![](ax5/new-page-tonight-2015-away/screen.png) |
| `new-page-tonight+2015+broken` | ![](light/new-page-tonight-2015-broken/screen.png) | ![](ax5/new-page-tonight-2015-broken/screen.png) |
| `new-page-tonight+2015+access` | ![](light/new-page-tonight-2015-access/screen.png) | ![](ax5/new-page-tonight-2015-access/screen.png) |
| `new-page-tonight+2015+apps` | ![](light/new-page-tonight-2015-apps/screen.png) | ![](ax5/new-page-tonight-2015-apps/screen.png) |
| `new-page-tonight+2015+unreadable` | ![](light/new-page-tonight-2015-unreadable/screen.png) | ![](ax5/new-page-tonight-2015-unreadable/screen.png) |
| `new-page-tonight-why+2015` | ![](light/new-page-tonight-why-2015/screen.png) | ![](ax5/new-page-tonight-why-2015/screen.png) |
| `new-page-lock-now+2015` | ![](light/new-page-lock-now-2015/screen.png) | ![](ax5/new-page-lock-now-2015/screen.png) |
| `new-page-lock-later+2015` | ![](light/new-page-lock-later-2015/screen.png) | ![](ax5/new-page-lock-later-2015/screen.png) |
| `new-page-lock-later-time+2015` | ![](light/new-page-lock-later-time-2015/screen.png) | ![](ax5/new-page-lock-later-time-2015/screen.png) |
| `new-page-skip-tonight+2015+alarm` | ![](light/new-page-skip-tonight-2015-alarm/screen.png) | ![](ax5/new-page-skip-tonight-2015-alarm/screen.png) |
| `new-page-goodnight+2310+early` | ![](light/new-page-goodnight-2310-early/screen.png) | ![](ax5/new-page-goodnight-2310-early/screen.png) |
| `new-page-end-early-lock+2310+early` | ![](light/new-page-end-early-lock-2310-early/screen.png) | ![](ax5/new-page-end-early-lock-2310-early/screen.png) |
| `new-page-sleep-in-day+1000` | ![](light/new-page-sleep-in-day-1000/screen.png) | ![](ax5/new-page-sleep-in-day-1000/screen.png) |
| `new-page-todays-tasks+0900+tasks` | ![](light/new-page-todays-tasks-0900-tasks/screen.png) | ![](ax5/new-page-todays-tasks-0900-tasks/screen.png) |
| `new-page-full-week+1000+full-week` | ![](light/new-page-full-week-1000-full-week/screen.png) | ![](ax5/new-page-full-week-1000-full-week/screen.png) |
| `new-page-unlock+2340+locked+one-used` | ![](light/new-page-unlock-2340-locked-one-used/screen.png) | ![](ax5/new-page-unlock-2340-locked-one-used/screen.png) |
| `new-page-unlock+2340+none-left` | ![](light/new-page-unlock-2340-none-left/screen.png) | ![](ax5/new-page-unlock-2340-none-left/screen.png) |
| `new-page-unlock-wait+0114+waiting` | ![](light/new-page-unlock-wait-0114-waiting/screen.png) | ![](ax5/new-page-unlock-wait-0114-waiting/screen.png) |
| `new-page-unlocked+0114+unlocked` | ![](light/new-page-unlocked-0114-unlocked/screen.png) | ![](ax5/new-page-unlocked-0114-unlocked/screen.png) |
| `new-page-unlock-none-left+2340+none-left` | ![](light/new-page-unlock-none-left-2340-none-left/screen.png) | ![](ax5/new-page-unlock-none-left-2340-none-left/screen.png) |
| `new-page-alarm-time+2015+alarm` | ![](light/new-page-alarm-time-2015-alarm/screen.png) | ![](ax5/new-page-alarm-time-2015-alarm/screen.png) |
| `new-page-alarm-set+2015+alarm` | ![](light/new-page-alarm-set-2015-alarm/screen.png) | ![](ax5/new-page-alarm-set-2015-alarm/screen.png) |
| `new-page-your-mornings+0900` | ![](light/new-page-your-mornings-0900/screen.png) | ![](ax5/new-page-your-mornings-0900/screen.png) |
| `new-page-tonight+0708+slept+tasks` | ![](light/new-page-tonight-0708-slept-tasks/screen.png) | ![](ax5/new-page-tonight-0708-slept-tasks/screen.png) |
| `new-page-tonight+2015+crashed` | ![](light/new-page-tonight-2015-crashed/screen.png) | ![](ax5/new-page-tonight-2015-crashed/screen.png) |
| `new-page-tonight+1000+test-on` | ![](light/new-page-tonight-1000-test-on/screen.png) | ![](ax5/new-page-tonight-1000-test-on/screen.png) |
| `new-page-tonight+2015+second-evening` | ![](light/new-page-tonight-2015-second-evening/screen.png) | ![](ax5/new-page-tonight-2015-second-evening/screen.png) |
| `new-page-setup-widget` | ![](light/new-page-setup-widget/screen.png) | ![](ax5/new-page-setup-widget/screen.png) |
