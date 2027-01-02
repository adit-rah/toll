# Renders

Commit `9b66706` · 2027-01-02 18:05 UTC · Xcode 26.6 · iPhone-SE-3rd-generation iOS-26-5

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light |
|---|---|
| `new-page-setup+new` | ![](light/new-page-setup-new/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) |
| `new-page-setup-window` | ![](light/new-page-setup-window/screen.png) **nothing to read: VoiceOver may be silent here** (ax.txt) |
| `new-page-setup-keeps-up+new: tap --label "I lose track of time on my phone"; tap --label "It’s my only free time"` | ![](light/new-page-setup-keeps-up-new-tap-label-I-lose-track-of-time-o/screen.png) |
| `new-page-setup-times` | ![](light/new-page-setup-times/screen.png) |
| `new-page-setup-found` | ![](light/new-page-setup-found/screen.png) |
| `new-page-setup-lock-times+asleep-2330` | ![](light/new-page-setup-lock-times-asleep-2330/screen.png) |
| `new-page-setup-apps` | ![](light/new-page-setup-apps/screen.png) |
| `new-page-setup-apps+screen-time` | ![](light/new-page-setup-apps-screen-time/screen.png) |
| `new-page-setup-plan+paused` | ![](light/new-page-setup-plan-paused/screen.png) |
| `new-page-tonight+2015` | ![](light/new-page-tonight-2015/screen.png) |
| `new-page-tonight+2150` | ![](light/new-page-tonight-2150/screen.png) |
| `new-page-tonight+2245` | ![](light/new-page-tonight-2245/screen.png) |
| `new-page-tonight+2340+locked` | ![](light/new-page-tonight-2340-locked/screen.png) |
| `new-page-tonight+0630+locked` | ![](light/new-page-tonight-0630-locked/screen.png) |
| `new-page-tonight+0708+slept+review-ready` | ![](light/new-page-tonight-0708-slept-review-ready/screen.png) |
| `new-page-tonight+2015+just-lock` | ![](light/new-page-tonight-2015-just-lock/screen.png) |
| `new-page-lock-now+2015` | ![](light/new-page-lock-now-2015/screen.png) |
| `new-page-lock-later+2015` | ![](light/new-page-lock-later-2015/screen.png) |
| `new-page-skip-tonight+2015+alarm` | ![](light/new-page-skip-tonight-2015-alarm/screen.png) |
| `new-page-unlock+2340+locked+one-used` | ![](light/new-page-unlock-2340-locked-one-used/screen.png) |
| `new-page-sleep+on-1221+nights-shown+1400` | ![](light/new-page-sleep-on-1221-nights-shown-1400/screen.png) |
| `new-page-sleep+nights-first+2235` | ![](light/new-page-sleep-nights-first-2235/screen.png) |
| `new-page-friends+named+2015` | ![](light/new-page-friends-named-2015/screen.png) |
| `new-page-friend+named+2015` | ![](light/new-page-friend-named-2015/screen.png) |
| `new-page-settings+alarm` | ![](light/new-page-settings-alarm/screen.png) |
| `new-page-settings+alarm: swipe --start-x 200 --start-y 500 --end-x 200 --end-y 120 --duration 0.15; swipe --start-x 200 --start-y 500 --end-x 200 --end-y 120 --duration 0.15` | ![](light/new-page-settings-alarm-swipe-start-x-200-start-y-500-end-x-/screen.png) |
| `new-page-locked-apps+later-weekends` | ![](light/new-page-locked-apps-later-weekends/screen.png) |
| `new-page-night-lock+later-weekends` | ![](light/new-page-night-lock-later-weekends/screen.png) |
| `new-page-always-open` | ![](light/new-page-always-open/screen.png) |
| `new-page-staying-safe` | ![](light/new-page-staying-safe/screen.png) |
| `new-page-health-signs: tap --label "I snore loudly"; tap --label "Continue"` | ![](light/new-page-health-signs-tap-label-I-snore-loudly-tap-label-Con/screen.png) |
| `new-page-cant-sleep+0114+locked` | ![](light/new-page-cant-sleep-0114-locked/screen.png) |
| `new-page-why-lastCoffee+measured-22` | ![](light/new-page-why-lastCoffee-measured-22/screen.png) |
| `new-page-sunday-next+on-1220+2015+week-wants-more+offer-earlier` | ![](light/new-page-sunday-next-on-1220-2015-week-wants-more-offer-earl/screen.png) |
| `new-page-test-running+on-0104+test-on` | ![](light/new-page-test-running-on-0104-test-on/screen.png) |
| `new-page-windows+earning` | ![](light/new-page-windows-earning/screen.png) |
| `new-widget-evening` | ![](light/new-widget-evening/screen.png) |
| `new-widget-locked` | ![](light/new-widget-locked/screen.png) |
| `new-widget-slept` | ![](light/new-widget-slept/screen.png) |
