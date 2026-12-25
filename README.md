# Renders

Commit `566fc934` · 2026-12-25 19:41 UTC · Xcode 27.2 · iPhone-17 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light | ax5 |
|---|---|---|
| `new-page-your-plan+loses-track+1300` | ![](light/new-page-your-plan-loses-track-1300/screen.png) | ![](ax5/new-page-your-plan-loses-track-1300/screen.png) |
| `new-page-your-plan+loses-track+0114+locked` | ![](light/new-page-your-plan-loses-track-0114-locked/screen.png) | ![](ax5/new-page-your-plan-loses-track-0114-locked/screen.png) |
| `new-page-your-plan+typed-times+1300` | ![](light/new-page-your-plan-typed-times-1300/screen.png) | ![](ax5/new-page-your-plan-typed-times-1300/screen.png) |
| `new-page-your-plan+steps-only+1300` | ![](light/new-page-your-plan-steps-only-1300/screen.png) | ![](ax5/new-page-your-plan-steps-only-1300/screen.png) |
| `new-page-your-plan+far-friend+1300` | ![](light/new-page-your-plan-far-friend-1300/screen.png) | ![](ax5/new-page-your-plan-far-friend-1300/screen.png) |
| `new-page-your-plan+loses-track+1300+new` | ![](light/new-page-your-plan-loses-track-1300-new/screen.png) | ![](ax5/new-page-your-plan-loses-track-1300-new/screen.png) |
| `new-page-your-plan+loses-track+1300+broken` | ![](light/new-page-your-plan-loses-track-1300-broken/screen.png) | ![](ax5/new-page-your-plan-loses-track-1300-broken/screen.png) |
| `new-page-why-lock+loses-track+1300` | ![](light/new-page-why-lock-loses-track-1300/screen.png) | ![](ax5/new-page-why-lock-loses-track-1300/screen.png) |
| `new-page-why-lock+loses-track+0114+locked` | ![](light/new-page-why-lock-loses-track-0114-locked/screen.png) | ![](ax5/new-page-why-lock-loses-track-0114-locked/screen.png) |
| `new-page-why-unlock+loses-track+1300` | ![](light/new-page-why-unlock-loses-track-1300/screen.png) | ![](ax5/new-page-why-unlock-loses-track-1300/screen.png) |
| `new-page-why-goOutside+typed-times+1300` | ![](light/new-page-why-goOutside-typed-times-1300/screen.png) | ![](ax5/new-page-why-goOutside-typed-times-1300/screen.png) |
| `new-page-why-goOutside+far-friend+1300` | ![](light/new-page-why-goOutside-far-friend-1300/screen.png) | ![](ax5/new-page-why-goOutside-far-friend-1300/screen.png) |
| `new-page-why-lastCoffee+loses-track+1300` | ![](light/new-page-why-lastCoffee-loses-track-1300/screen.png) | ![](ax5/new-page-why-lastCoffee-loses-track-1300/screen.png) |
| `new-page-why-dimLights+steps-only+1300` | ![](light/new-page-why-dimLights-steps-only-1300/screen.png) | ![](ax5/new-page-why-dimLights-steps-only-1300/screen.png) |
| `new-page-why-freeTime+loses-track+1300` | ![](light/new-page-why-freeTime-loses-track-1300/screen.png) | ![](ax5/new-page-why-freeTime-loses-track-1300/screen.png) |
| `new-page-why-reminder+loses-track+1300` | ![](light/new-page-why-reminder-loses-track-1300/screen.png) | ![](ax5/new-page-why-reminder-loses-track-1300/screen.png) |
| `new-page-why-tomorrowsTasks+cant-stop-thinking+1300` | ![](light/new-page-why-tomorrowsTasks-cant-stop-thinking-1300/screen.png) | ![](ax5/new-page-why-tomorrowsTasks-cant-stop-thinking-1300/screen.png) |
| `new-page-why-alarm+loses-track+1300` | ![](light/new-page-why-alarm-loses-track-1300/screen.png) | ![](ax5/new-page-why-alarm-loses-track-1300/screen.png) |
| `new-page-change-dimLights+loses-track+1300` | ![](light/new-page-change-dimLights-loses-track-1300/screen.png) | ![](ax5/new-page-change-dimLights-loses-track-1300/screen.png) |
| `new-page-change-lastCoffee+loses-track+1300` | ![](light/new-page-change-lastCoffee-loses-track-1300/screen.png) | ![](ax5/new-page-change-lastCoffee-loses-track-1300/screen.png) |
| `new-page-plan-so-far+loses-track+1300` | ![](light/new-page-plan-so-far-loses-track-1300/screen.png) | ![](ax5/new-page-plan-so-far-loses-track-1300/screen.png) |
| `new-page-plan-so-far+typed-times+1300` | ![](light/new-page-plan-so-far-typed-times-1300/screen.png) | ![](ax5/new-page-plan-so-far-typed-times-1300/screen.png) |
| `new-page-ask-coffee+sleeps-fine+1300` | ![](light/new-page-ask-coffee-sleeps-fine-1300/screen.png) | ![](ax5/new-page-ask-coffee-sleeps-fine-1300/screen.png) |
| `new-page-ask-wakes+sleeps-fine+1300` | ![](light/new-page-ask-wakes-sleeps-fine-1300/screen.png) | ![](ax5/new-page-ask-wakes-sleeps-fine-1300/screen.png) |
| `new-page-ask-outside+sleeps-fine+1300` | ![](light/new-page-ask-outside-sleeps-fine-1300/screen.png) | ![](ax5/new-page-ask-outside-sleeps-fine-1300/screen.png) |
| `new-page-ask-leaving+loses-track+1300` | ![](light/new-page-ask-leaving-loses-track-1300/screen.png) | ![](ax5/new-page-ask-leaving-loses-track-1300/screen.png) |
| `new-page-leaving-weekdays+loses-track+1300` | ![](light/new-page-leaving-weekdays-loses-track-1300/screen.png) | ![](ax5/new-page-leaving-weekdays-loses-track-1300/screen.png) |
| `new-page-ask-as-far+loses-track+1300` | ![](light/new-page-ask-as-far-loses-track-1300/screen.png) | ![](ax5/new-page-ask-as-far-loses-track-1300/screen.png) |
| `new-page-ask-kept+loses-track+1300` | ![](light/new-page-ask-kept-loses-track-1300/screen.png) | ![](ax5/new-page-ask-kept-loses-track-1300/screen.png) |
| `new-page-ask-as-far+far-friend+1300` | ![](light/new-page-ask-as-far-far-friend-1300/screen.png) | ![](ax5/new-page-ask-as-far-far-friend-1300/screen.png) |
| `new-page-ask-coffee+sleeps-fine+0114+locked` | ![](light/new-page-ask-coffee-sleeps-fine-0114-locked/screen.png) | ![](ax5/new-page-ask-coffee-sleeps-fine-0114-locked/screen.png) |
| `new-page-offer+loses-track+1300` | ![](light/new-page-offer-loses-track-1300/screen.png) | ![](ax5/new-page-offer-loses-track-1300/screen.png) |
| `new-page-offer+late-scroller+1300` | ![](light/new-page-offer-late-scroller-1300/screen.png) | ![](ax5/new-page-offer-late-scroller-1300/screen.png) |
| `new-page-offer+night-owl+1300` | ![](light/new-page-offer-night-owl-1300/screen.png) | ![](ax5/new-page-offer-night-owl-1300/screen.png) |
| `new-page-offer+far-friend+1300` | ![](light/new-page-offer-far-friend-1300/screen.png) | ![](ax5/new-page-offer-far-friend-1300/screen.png) |
| `new-page-ask-leave-open+loses-track+1300` | ![](light/new-page-ask-leave-open-loses-track-1300/screen.png) | ![](ax5/new-page-ask-leave-open-loses-track-1300/screen.png) |
| `new-page-ask-fewer-nights+loses-track+1300` | ![](light/new-page-ask-fewer-nights-loses-track-1300/screen.png) | ![](ax5/new-page-ask-fewer-nights-loses-track-1300/screen.png) |
| `new-page-why-dimLights+loses-track+1300: tap --label "Change this time"` | ![](light/new-page-why-dimLights-loses-track-1300-tap-label-Change-thi/screen.png) | ![](ax5/new-page-why-dimLights-loses-track-1300-tap-label-Change-thi/screen.png) |
| `new-page-ask-leaving+loses-track+1300: tap --label "Weekends"` | ![](light/new-page-ask-leaving-loses-track-1300-tap-label-Weekends/screen.png) | ![](ax5/new-page-ask-leaving-loses-track-1300-tap-label-Weekends/screen.png) |

Job 20261225T193200Z-a25ad1fb.
