# Renders

Commit `82dbbf62e` · 2027-01-02 17:25 UTC · Xcode 27.2 · iPhone-15 iOS-27-2

Each folder holds screen.png, ui.json (accessibility tree), log.txt (app log), launch.txt, and any
crash report. Where the time went: timings.txt. Where the accessibility tree was empty, ax.txt has
the app's CPU use and a sample of what it was doing.

| Scenario | light |
|---|---|
| `new-page-setup+new+2015` | ![](light/new-page-setup-new-2015/screen.png) |
| `new-page-setup+new+2015: tap --label "Get started"; tap --label "I lose track of time on my phone"; tap --label "It’s my only free time"` | ![](light/new-page-setup-new-2015-tap-label-Get-started-tap-label-I-lo/screen.png) |
| `new-page-setup+new+2015: tap --label "Get started"; tap --label "I lose track of time on my phone"; tap --label "It’s my only free time"; tap --label "Continue"` | ![](light/new-page-setup-new-2015-tap-label-Get-started-tap-label-I-lo/screen.png) |
| `new-page-setup+new+2015: tap --label "Get started"; tap --label "I lose track of time on my phone"; tap --label "It’s my only free time"; tap --label "Continue"; tap --label "Use Apple Health"` | ![](light/new-page-setup-new-2015-tap-label-Get-started-tap-label-I-lo/screen.png) |
| `new-page-setup+new+2015: tap --label "Get started"; tap --label "I lose track of time on my phone"; tap --label "It’s my only free time"; tap --label "Continue"; tap --label "Use Apple Health"; tap --label "Use these times"` | ![](light/new-page-setup-new-2015-tap-label-Get-started-tap-label-I-lo/screen.png) |
| `new-page-setup+new+2015: tap --label "Get started"; tap --label "I lose track of time on my phone"; tap --label "It’s my only free time"; tap --label "Continue"; tap --label "Use Apple Health"; tap --label "Use these times"; tap --label "Choose apps"` | ![](light/new-page-setup-new-2015-tap-label-Get-started-tap-label-I-lo/screen.png) |
| `new-page-setup+new+2015: tap --label "Get started"; tap --label "I lose track of time on my phone"; tap --label "It’s my only free time"; tap --label "Continue"; tap --label "Use Apple Health"; tap --label "Use these times"; tap --label "Choose apps"; tap --label "Remind me before apps lock"; tap --label "Wake me up"` | ![](light/new-page-setup-new-2015-tap-label-Get-started-tap-label-I-lo/screen.png) |
| `new-page-setup+new+2015: tap --label "Get started"; tap --label "I lose track of time on my phone"; tap --label "It’s my only free time"; tap --label "Continue"; tap --label "Use Apple Health"; tap --label "Use these times"; tap --label "Choose apps"; tap --label "Remind me before apps lock"; tap --label "Wake me up"; tap --label "Continue"` | ![](light/new-page-setup-new-2015-tap-label-Get-started-tap-label-I-lo/screen.png) |
| `new-page-setup+new+2015: tap --label "Get started"; tap --label "I lose track of time on my phone"; tap --label "It’s my only free time"; tap --label "Continue"; tap --label "Use Apple Health"; tap --label "Use these times"; tap --label "Choose apps"; tap --label "Remind me before apps lock"; tap --label "Wake me up"; tap --label "Continue"; tap --label "Start tonight"` | ![](light/new-page-setup-new-2015-tap-label-Get-started-tap-label-I-lo/screen.png) |

Job 20270102T170858Z-1751b19d.
