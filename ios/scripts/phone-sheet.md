# Phone sheet

What has to be seen on a real iPhone before a store release. Test builds don't wait for it.
`ios/scripts/check-phone-sheet.py` refuses a release while a row is empty, not a pass, or was seen on
a version older than a change to what it covers.

Fill in: **who** (a role, never a name), **phone** (model and iOS), **version** (the tag it ran,
`1.2.3`), **date** (`2027-01-31`), **result** (`pass`, or what happened). **covers** is the folders the
row depends on; when a part gets a folder of its own, name it here in place of `ios/`.

| id | what to see | piece | covers | who | phone | version | date | result |
|----|-------------|-------|--------|-----|-------|---------|------|--------|
| nights | Five ordinary nights lock and unlock on time | 12 | ios/ | | | | | |
| widget-lock | Lock from the widget 50 times on each of 3 iPhones, also after force quit and restart: locked within 2 seconds, at most 3 failures in 150 | 21 | ios/ | | | | | |
| five-minutes | Unlock for 5 minutes with the app closed locks again every time, also after a restart | 15 | ios/ | | | | | |
| update | A new build installed during a lock: stays locked, unlocks on time | 4 | ios/ | | | | | |
| delete | What happens to the apps when the app is deleted or offloaded during a lock | 4 | ios/ | | | | | |
| calls | A call and a message arrive in a locked chat app | 4 | ios/ | | | | | |
| alarms | 20 nights on two locked iPhones, no alarm late | 17 | ios/ | | | | | |
| widget-refresh | A button on the locked app, 20 times: the widget changes within 5 minutes | 21 | ios/ | | | | | |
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
| bare-page | Crash the app twice while it opens, and freeze it twice: the next opening is the bare page each time, and its "It's urgent" unlocks apps | 47 | ios/ | | | | | |
| no-false-alarm | A week of ordinary use, with a restart, an update, a flat battery and swiping the app away: the bare page never comes | 47 | ios/ | | | | | |
