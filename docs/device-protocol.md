# Device protocol

What only a real iPhone can show. A wrong or missed lock or unlock stops a release. "Built" means tested; "works on an iPhone" needs a person, a phone, a version and a date, written in the last column.

| # | Do | Expect | Phone, version, date, who |
|---|---|---|---|
| 1 | Fresh install, finish setup, allow Screen Time, choose apps | Each question appears when used, with true words | |
| 2 | Leave Dusk closed until the lock time | The chosen apps lock within 2 minutes; calls still work | |
| 3 | Leave it closed until the unlock time | They unlock within 2 minutes | |
| 4 | "Lock apps now", then "Undo" | Locks at once; Undo unlocks | |
| 5 | On a locked app, "Unlock my apps", then "It’s urgent" | iPhone's menu shows three choices. The app is open at once, without opening it again, and locks after 5 minutes | |
| 6 | In the same menu, "I need 5 minutes" | Dusk opens. A 1-minute wait, 5 minutes unlocked, locked again | |
| 7 | Restart the phone during a lock | Still locked, and unlocks on time | |
| 8 | Force-quit Dusk during a lock | Still unlocks on time | |
| 9 | Change time zone during a lock | No lock outlasts 14 hours | |
| 10 | A lock that depends on home: leave and return, Dusk closed | Unlocks away, locks at home | |
| 11 | Turn off Screen Time access during a lock | Apps unlock, and Dusk says why | |
| 12 | Update from the last build during a lock | No app stays locked past its time | |
| 13 | An alarm, with the phone silent | It rings at its time | |
| 14 | Start the voice, lock the screen | It keeps speaking, then stops by itself | |
| 15 | "Delete everything" by day | Nothing stays locked; setup starts over | |
| 16 | Buy a window, then "Restore purchase" after reinstalling | The window comes back | |
| 17 | The largest text, VoiceOver and Reduce Motion, on the smallest iPhone | Every step above can be done | |
| 565 | The night-condition pass (`docs/releasing.md`): in the dark, lowest brightness, one hand, lying down | Nothing glares or waits | |
