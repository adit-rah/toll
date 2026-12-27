# Phone sheet

What has to be seen on a real iPhone before a store release. Test builds don't wait for it.
`ios/scripts/check-phone-sheet.py` refuses a release while a row is empty, not a pass, or was seen on
a version older than a change to what it covers.

Fill in: **who** (a role, never a name), **phone** (model and iOS), **version** (the tag it ran,
`1.2.3`), **date** (`2027-01-31`), **result** (`pass`, or what happened). **covers** is the folders the
row depends on; when a part gets a folder of its own, name it here in place of `ios/`.

| id | what to see | piece | covers | who | phone | version | date | result |
|----|-------------|-------|--------|-----|-------|---------|------|--------|
| help-urgent | Before the four below: lock now, tap “It’s urgent” on the locked page. Every chosen app opens. Keep it ready for the rest | 12 | ios/ | | | | | |
| help-pick | In the app list pick Phone, then FaceTime, then Messages: can each be picked, and with the lock on is each shut? (Phone test, “Can you still call and text?”, for this and the next three) | 12 | ios/ | | | | | |
| help-all | Pick “All Apps & Categories”: with the lock on, are Phone, FaceTime and Messages shut? Once with all three under Settings, Screen Time, Always Allowed, once with them taken off | 12 | ios/ | | | | | |
| help-call | While Phone is shut, a call link from the app to your own number or your voicemail goes through. Never an emergency or crisis number | 12 | ios/ | | | | | |
| help-text | While Messages is shut, a text link from the app to your own number goes through. Never a crisis number | 12 | ios/ | | | | | |
| nights | Five ordinary nights lock and unlock on time | 12 | ios/ | | | | | |
| widget-lock | Lock from the widget 50 times on each of 3 iPhones, also after force quit and restart: locked within 2 seconds, at most 3 failures in 150 | 21 | ios/ | | | | | |
| five-minutes | Unlock for 5 minutes with the app closed locks again every time, also after a restart | 15 | ios/ | | | | | |
| update | A new build installed during a lock: stays locked, unlocks on time | 4 | ios/ | | | | | |
| carried | A lock set up in v0.3.11 is still there after updating: same times, same apps and as many; a daytime lock arrives turned off | 4 | ios/ | | | | | |
| delete | What happens to the apps when the app is deleted or offloaded during a lock | 4 | ios/ | | | | | |
| calls | A call and a message arrive in a locked chat app | 4 | ios/ | | | | | |
| alarms | 20 nights on two locked iPhones, no alarm late | 17 | ios/ | | | | | |
| alarm-flight | Two iPhones, app closed throughout. A: on Friday morning choose another time for Saturday, over a day ahead, change the time zone by 5 hours with no alarm in between: note which hour Saturday rings by. B: the same, and stop one alarm after the change: Saturday rings by the new clock | 17 | ios/Packages/Alarm/ ios/Packages/Next/ | | | | | |
| alarm-weeks | Take the alarm off one Saturday, change the time zone, and never open the app. After one ordinary alarm is stopped with Stop, the next Saturday rings by the new clock. If no alarm at all was stopped, note the hour | 17 | ios/Packages/Alarm/ ios/Packages/Next/ | | | | | |
| alarm-im-up | With the app swiped away and apps locked, tap "I'm up" on a ringing alarm: it goes quiet, apps unlock, the app opens. Its words can be read on its button | 17 | ios/Packages/Alarm/ ios/Packages/Next/ | | | | | |
| widget-refresh | A button on the locked app, 20 times: the widget changes within 5 minutes | 21 | ios/ | | | | | |
| widget-closed | With the app closed, 20 taps on a widget button: each does it, and the first says how long it took | 21 | ios/ | | | | | |
| rain | The rain window left open on a nightstand for an evening: battery used, and how warm; its widget draws | 34 | ios/Packages/Windows/ | | | | | |
| memory | The monitor stays under its memory limit when it asks for a refresh | 4 | ios/ | | | | | |
| drawing | Every widget size, tinted and in StandBy, on the oldest iPhone supported | 32 | ios/ | | | | | |
| friend-note | 50 notes and 50 goodnights to a still phone: 9 in 10 arrive or redraw within 5 minutes | 36 | ios/ | | | | | |
| invite-preview | The invitation in Messages shows our picture and the sender's name | 37 | ios/ | | | | | |
| which-app | 3 apps from a locked group each give their own token, the same after restart, update and 2 weeks | 15 | ios/ | | | | | |
| quiet-note | A goodnight to a locked phone leaves the screen dark | 36 | ios/ | | | | | |
| invite-link | The invitation link opens right with the app and without | 37 | ios/ | | | | | |
| place | With the app closed, walk in and out 10 times; note the location permission it needs | 4 | ios/ | | | | | |
| daylight | How long after a walk daylight reaches the iPhone | 31 | ios/ | | | | | |
| health | Health data is read at the next unlock, never at night | 33 | ios/ | | | | | |
| voice-locked | In bed: Play, lock the screen, lay the phone face down. A word about every 10 seconds, quiet after 10 minutes and nothing later | 39 | ios/Packages/Voice/ ios/Packages/Screens/Sources/CantSleepPages/ | | | | | |
| voice-mute | With the mute switch on and the volume low: Play is heard, starts softly, and the volume stays where it was. The voice is one you can lie and listen to, also in airplane mode | 39 | ios/Packages/Voice/ ios/Packages/Screens/Sources/CantSleepPages/ | | | | | |
| voice-headphones | Pull out or take off headphones mid-word: quiet at once, nothing from the speaker, and it stays quiet | 39 | ios/Packages/Voice/ ios/Packages/Screens/Sources/CantSleepPages/ | | | | | |
| voice-call | Decline a call within a minute: quiet at once, then it goes on softly. Take one for over a minute: it stays quiet, and Play goes on with the time that is left. Let a timer ring and stop it: it goes on | 39 | ios/Packages/Voice/ ios/Packages/Screens/Sources/CantSleepPages/ | | | | | |
| locked-app | Open a locked app: it says its own name and when it unlocks. Again at the largest text, where nothing is cut. Past the unlock time with the app still locked: its one button opens it | 15 | ios/ShieldConfig/ ios/ShieldAction/ ios/Packages/Look/Sources/Words/ | | | | | |
| help-extension | Choose a contact whose number has an extension, then call them from “Call or text for help”: the call goes to that number, and the extension follows after a pause | 39 | ios/Packages/Screens/Sources/CantSleepPages/ ios/Packages/Start/ | | | | | |
| voice-alarm | Play 5 minutes before an alarm, and again while one rings: never over the alarm, and the alarm sounds as loud as ever | 39 | ios/Packages/Voice/ ios/Packages/Screens/Sources/CantSleepPages/ | | | | | |
| bare-page | Crash the app twice while it opens, and freeze it twice: the next opening is the bare page each time, and its "It's urgent" unlocks apps | 47 | ios/ | | | | | |
| no-false-alarm | A week of ordinary use, with a restart, an update, a flat battery and swiping the app away: the bare page never comes | 47 | ios/ | | | | | |
| full-iphone | With no room left, change a plan answer: the page keeps it, a card comes after a minute by day and never at night, and with room again the change is there after closing the app | 47 | ios/ | | | | | |
| locked-save | Change something, lock the iPhone at once and swipe the app away after unlocking: the change is there | 47 | ios/ | | | | | |
| crash-lines | After two crashes, "Share what happened" shows where it stopped, and nothing else about them | 47 | ios/ | | | | | |
