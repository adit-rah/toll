# Device protocol

MVP spec §11 and the device checks of §5. Two phones, five nights. Everything is read from the transition log (Settings → Transition log). Write results in the tables below and anything that changes the mechanism in `docs/decisions.md`. **A missed or late transition is a stop-and-ask (spec §13): report it before building on it.**

## Install
1. Merge the pull request. The `release` workflow tags the next version once CI passes, and Xcode Cloud sends it to TestFlight (`docs/releasing.md`).
2. On each phone, go through setup. Note every location prompt's exact words and when it appeared, for unknown 5. Choose **Allow While Using App**, then **Change to Always Allow** when asked, and check Precise Location is on (Settings → the app → Location). On the blocklist screen, block a few apps and one whole category (decisions D27).
3. For daytime testing, set Settings → Sleep window to cover the next hour (outside a block it applies at once).

## Reading the log
Each line: time · cause · `→ on/off` (changed) or `= on/off` (a wake that changed nothing) · home/away · window. Causes: `windowStart`, `windowEnd`, `sweepStart`, `sweepEnd` (the monitor), `arrived`, `left` (region events), `blockScreen` (a button on the block screen), `edit`, `launch`, `foreground` (the app; logged only when they change something).

Pass (spec §11): every expected transition within two minutes of the real event, no missed block-on, no block on after the window ends.

## Nightly scenarios
| # | Scenario | Expect in the log | Phone A | Phone B |
|---|---|---|---|---|
| 1 | Home at window start | `windowStart → on` at the start time | | |
| 2 | Arrive after start | `arrived → on` within 2 min of crossing the radius | | |
| 3 | Leave and return mid-window | `left → off`, later `arrived → on` | | |
| 4 | Restart mid-window, do not unlock for 10 min, then unlock | Block still on after unlock; note what the log shows before unlocking | | |
| 5 | Force-quit the app mid-window, then leave and return | `left`/`arrived` still arrive with the app force-quit | | |
| 6 | Low Power Mode all night | 1 and the morning end as normal | | |
| 7 | Airplane mode overnight | Morning `windowEnd → off` or `sweepStart → off`; note region events after | | |
| 8 | Location downgraded to While Using mid-window, open the app, then leave | `permission` line; Status drops "if you're home"; the block stays on wherever you go until the window ends (D8) | | |
| 9 | Morning | `windowEnd → off` at the end time, `sweepStart = off` a minute later | | |
| 10 | Clock moved forward an hour during a block (Settings → General → Date & Time) | Block stays on; it ends at the real end time | | |
| 11 | Edit the window during a block | Settings shows the edit; it applies after `→ off` | | |
| 12 | Tap Never mind on the block screen after the end time (if the block is ever still up) | `blockScreen → off` | | |
| 18 | A second block (Study at another place, 15 min from now) | `windowStart` with `active` naming both while they overlap; each ends on its own | | |
| 19 | Upgrade from v0.2.0 (single Sleep block) | Sleep block and Home carried over; `windowStart` names new schedules; no `sleep.window` lines after | | |

| 13 | Door used: block screen → Unlock in Dusk → choose one app → wait 90 s → use it with the app closed | `doorChosen`, `doorStart` (door open), then `doorEnd` 5 min after it opened, on the clock (D31) | | |
| 14 | Door opened, then the phone locked for 10 min | `doorEnd` still 5 min after opening; the app is blocked again when unlocked | | |
| 15 | Door cancelled during the wait | `doorCancelled`; Status still shows the same unlocks left | | |
| 16 | Door regretted: Lock again within 2 min | `doorLocked`; unlocks back to where they were | | |
| 17 | Leave the app during the wait | The app opens anyway at the end of the wait (`doorStart`) | | |
| 20 | Block screen of an app → Unlock in Dusk (D41) | Dusk opens on "Open for 5 minutes?" with that app's icon and name; Start the wait opens that app after 90 s; "Choose a different app" opens Apple's picker | Pass (21 Nov, founder) | |
| 21 | In Apple's picker at the door, pick two apps, then a whole category | "Choose one app" with what was picked; Choose again reopens the picker | Pass (21 Nov, founder) | |
| 22 | Settings › Screen Time with Dusk denied | Note whether Settings has a switch for Dusk; if not, Permissions' note drops "or in Settings › Screen Time" | Pass (21 Nov, founder) | |
| 23 | Unlock in Dusk → Start the wait → Cancel; again, then Lock again within 2 min (#47) | Both close the sheet; it doesn't offer the same app again | Pass (21 Nov, founder) | |
| 24 | Spend the third unlock, let it close, then open a blocked app (#47) | No "Unlock in Dusk" button; the subtitle says no unlocks are left and when one returns. If the old button shows, note when it goes | Pass (21 Nov, founder) | |
| 25 | At the door, pick an app that no block lists (#47) | "That app isn't blocked right now"; no wait starts and nothing is spent | Pass (21 Nov, founder) | |
| 26 | Stay on "Open one app for 5 minutes?" for 3 minutes (#47) | The sheet stays until Not now | Pass (21 Nov, founder) | |
| 27 | After setup, switch Screen Time off for Dusk (Settings › Screen Time, or remove its access), then open Dusk (#45) | Home says "Screen Time off · Not blocking" with a "Turn on" card; Turn on shows the prompt again, or opens Settings if it can't. Note which | Pass (21 Nov, founder) | |
| 28 | Screen Time off for a night, then back on (#60) | Settings › Transition log shows "Screen Time off" on that night's lines; This week shows the night as "off", not as blocked | Pass (21 Nov, founder) | |
| 29 | Location While Using; save a Study block at a place, choose "Only at …" (#63) | No block during its hours away from the place or at it; rows say "Needs Always location"; after switching to Always it runs only at the place | Pass (21 Nov, founder) | |
| 30 | A night away, then a blocked night, with an unlock spent before (#61) | The refill's "N more blocked nights" drops by one only after the blocked night | | |
| 31 | Block screen of an app on a Study block, then on Sleep, with 2 unlocks left (#75) | The picture is a book over ●●○ for Study, a moon over ●●○ for Sleep | | |
| 32 | After two nights, Settings › Transition log › Share night records (#51) | A file with one line per ended night; tonight's isn't there until it ends; opening the app again adds no duplicates | | |
| 33 | After a blocked night with two "Never mind" taps, open the app at 8 am (#103) | Tonight shows "Apps locked last night": a moon → sun bar with the real on and off times, "You chose sleep 2 times", last night's dot filled | | |
| 34 | Pause for 10 minutes during the night, open the app the next morning (#103) | The bar has a gap at the pause; VoiceOver reads "open from … to …" | | |
| 35 | Open the app at 12:01 pm after a blocked night (#103) | The morning card is gone; the hero shows "Apps lock at" and tonight's start | | |
| 36 | Monday morning after a week of nights, then again after Monday's night starts (#103) | Your sleep reads "A new week · N nights last week" over seven empty dots, then "This week" with Monday filled | | |
| 37 | Let the transition log trim (more than 10 nights), then compare Your sleep's count before and after (#103) | The count never drops | | |
| 38 | During a pause (#99, D67), open apps from every active block | Every blocked app, site and category opens, across all blocks at once | | |
| 39 | Start a pause, close Dusk, wait | Shields come back 10:00 after the wait ends, with the app closed (the DeviceActivity warning, 5 min before the 15-min interval ends) | | |
| 40 | Lock again within 2 minutes of a pause opening; then another pause, locked again after 3 minutes | The first: shields back at once and the dots back to the same count. The second: the pause stays spent | | |
| 41 | Cancel during the 60-second wait | Nothing spent; the dots are unchanged | | |
| 42 | Spend all 3, then check Sunday night, Monday 11:59 am and Monday 12:00 pm | None back until noon Monday, then 3, on the shield subtitle, Tonight's dots and the sheet | | |
| 43 | With 0 left, open a blocked app | The block screen has no pause button and reads "No pauses left. They come back Monday." | | |
| 44 | Fresh install, onboarding with no location ever asked; leave the phone away from where you sleep (#102) | No location prompt in onboarding. The block comes on at the night's start wherever the phone is (Sleep has no place). Tonight reads "Anywhere · starts in …" before it, and the block goes off at the night's end | | |
| 45 | The morning after row 44: Tonight shows "Only when I'm home?"; tap Set home → This is home → Allow → Always; that night, arrive home after the start (#102) | The card appears after the night ends, not before. After the sheet, Settings › Only when I'm home reads On and the card is gone. That night it stays off while away, then comes on at arrival. Repeating with "Not now": the card never returns and the Settings row stays | | |
| 46 | The morning after the first night (home set, or after the home card): Tonight shows "A heads-up before your night?" with a bell and "10:10 pm · 20 min before your night"; tap Turn on → Allow; swipe Dusk away and wait for the evening (#104) | The prompt appears only after Turn on, never in onboarding. The card is gone and Settings › Heads-up is on. At 20 min before the start, with Dusk closed, one silent notification: "Night starts in 20 min" / "10:30 pm – 7:00 am" | | |
| 47 | In the day, change the night's start 30 min later and close Dusk. Then during a night, change it back (held), and don't open Dusk until the next evening | The heads-up follows the new start. After the held edit, the next evening's follows the edited hours | | |
| 48 | Don't open Dusk for three days | A heads-up every evening, 20 min before each night | | |
| 49 | Settings › Heads-up off; wait for the evening. Turn it on again | None that evening; after turning it on, the next one is on time | | |
| 50 | Fresh install: "Not now" on the card. Another install: deny at the prompt | "Not now": the card never returns, nothing arrives. Denied: nothing arrives; Settings › Heads-up reads "Off in iOS Settings" and opens Dusk's iOS Settings page; allow there, return, and the row is on and the heads-up comes that evening | | |
| 51 | The evening of the last free night, then the evening after (not bought); separately, Screen Time off for Dusk, then open Dusk | One on the last free night, none after. With Screen Time off: none | | |
| 52 | Over five nights, check Notification Center | Only heads-ups from Dusk, nothing else | | |
| 53 | Blocks › New block › Gym (#89) | Apple's apps picker opens at once; after Done the editor shows "Gym", 6:00 pm – 7:00 pm, M–F, Place Anywhere; Save saves with one tap | | |
| 54 | New block › Study, pick apps, then Place › Current location › Use this place › Save block | Saved in 4 taps after the apps; the row reads the place and "9 am – 5 pm · Weekdays" | | |
| 55 | Edit Study: rename to "Library", change kind to Work, change Until to 6:00 pm inline, Save | Row and block screen read "Library" with the briefcase; hours 9 am – 6 pm; name and hours kept, not reset by the kind change | | |
| 56 | Type a 30-character name; then clear it to spaces | Typing stops at 24 characters; with only spaces Save is off | | |
| 57 | With 8 time windows used, change a block's hours to new times inline | The "Up to 8 time windows" note appears and Save stays off until the hours are put back | | |
| 58 | During Study's hours (night not on), open Tonight | The hero shows tonight's start or the morning card; one grey line "Study on until 5:00 pm" with lock and book, and Pause beside it; Pause lifts every block | | |
| 59 | During the night with Study also on | The hero is "Apps locked until"; the Study line has no Pause capsule | | |
| 60 | Location While Using, home not set, Study at a place | Tonight shows no location card; Blocks shows Study's row with "Anywhere" | | |
| 61 | Open the Blocks tab, then any block editor | The night card leads (moon – sun); the editor hides the tab bar and Save is fully visible | | |
| 62 | The morning after the 7th night the lock ran (#118) | Tonight's card shows the Big Dipper tile, "7 nights. The Big Dipper is in your sky." and share. Your sleep's sky shows 7 stars with the last in amber, fading in once; reopening doesn't fade again | | |
| 63 | Tap share on a landmark morning | The share sheet shows the sky and "7 nights locked"; saving to Photos works. No network prompt; nothing else is in the image | | |
| 64 | A night away after a lock night; check the next morning and during the following night | No new star and the same count; the amber star turns white once the next night starts | | |
| 65 | VoiceOver on Your sleep | "Your sky. N nights locked. M constellations."; "Share" only on landmark days | | |
| 66 | Reduce Motion on, the morning after a night | The newest star still crossfades 200 ms; nothing else moves | | |
| 67 | AX5 on a landmark morning | The sky stays full width; the landmark shape stacks above its line; nothing is truncated | | |
| 68 | Evening before the night, home set | "Apps lock at", 10:30 pm, "At home · starts in …"; nothing says "phone-free" | | |
| 69 | Weekday-only night, Saturday afternoon | "Apps lock Monday at" | | |
| 70 | During the night, Pause, wait out the 60 s, swipe the sheet down | Hero "Paused until hh:mm · Then locked until 7:00 am" with Lock again; the sheet closes freely; Lock again locks; after 10 min "Apps locked until" returns with the app closed | | |
| 71 | Leave home during the night | "Night ends at 7:00 am · Apps lock when you're home"; no pill | | |
| 72 | In the free nights, tap the pill | Purchase sheet; the pill dims on press; VoiceOver reads its hint | | |
| 73 | On a weekday, tap the night, Study and Gym on the strip; tap Edit | Each snippet is right; Edit opens that block's editor and Back reads "Tonight" | | |
| 74 | VoiceOver across the strip | "Now, …", then one element per segment with its snippet and an "Edit …" action | | |
| 75 | AX5: tap the night | The snippet opens as a sheet and scrolls; the state is above any card | | |
| 76 | Morning after a locked night | "Apps locked last night", "You chose sleep N times", "Tonight 10:30 pm" over the strip | | |
| 77 | Your sleep with Study used that week | "N h locked at night" excludes Study's hours; "N nights locked" | | |
| 78 | During the free nights, note "Night N of 14", delete Dusk, reinstall, open it (#115) | Welcome shows the trial still running; after setup the pill shows the same "Night N of 14 free"; Settings shows "Free nights · Night N of 14" | | |
| 79 | On a second iPhone on the same Apple ID with iCloud Keychain on, install Dusk and wait for Keychain to sync | Welcome and Ready continue from the first phone's start ("Free until the morning of …" matches), or "Free nights used" if they ended; the pill matches | | |
| 80 | On the second phone, finish setup before the Keychain item arrives, then reopen later | The night count jumps to match the first phone; the free nights end on the same morning | | |
| 81 | With iCloud Keychain off, set up, then delete and reinstall | Same night count as before; nothing else changes | | |
| 82 | Last free night: look at the pill | "Last free night tonight", 13 segments filled and the 14th outlined, on the amber tint | | |
| 83 | With no night on, set Settings › Before bed to Fixed 30 (#113) | Tonight's lock starts 30 min before bed; the night still ends at wake | | |
| 84 | During a locked night, change Before bed to Fixed 45 | Tonight's lock is unchanged and the row says "From tomorrow night"; tomorrow it locks 45 min before bed | | |
| 85 | Change the gap from 15 to 45, open Dusk, check pending notifications | The heads-up moves 30 min earlier, to 20 min before the new lock | | |
| 86 | New install, finish setup at 3 pm | The lock starts at bed − 15 that night; the heads-up comes 35 min before bed | | |
| 87 | After a week with ≥4 locked nights and ≤1 pause before bed, open Dusk Monday after noon | "This week, apps lock 30 min before bed · Up from 15"; "Keep 15" puts the lock back at bed − 15 that night | | |
| 88 | Install a build from before D76, update, open the day after a night | The night is unchanged; Tonight offers "Lock apps 15 min before bed?"; "Turn on" makes it 15, growing | | |
| 89 | Turn Screen Time off for Dusk midweek, then back on | At Monday noon the gap eases by 15 and doesn't grow for the next 2 Mondays | | |
| 90 | Run a night, foreground the app next morning, share the night records (#121) | Each line has `dusk.locked_min` (about 510 for 10:30 pm – 7:00 am, less 10 per pause) and `dusk.taps` with one time per "Never mind" | | |
| 91 | After 15+ nights, open Your sleep › All time | Nights and hours count every night since setup, not only the last ~10 | | |
| 92 | Home set: during the night, Settings › Only when I'm home › Use anywhere | The sheet closes, the row reads "Off from 7:00 am", and the night stays home-gated until it ends | | |
| 93 | Blocks › your night › Place | The same map opens, with "Use anywhere" under it | | |
| 94 | Open a blocked website | "This site is blocked for the night." | | |
| 95 | With pauses left, open a blocked app | The second button reads "Use a pause" (D127; "Open Dusk to pause" before it) | | |
| 96 | Restore purchase in Settings with a purchase on the Apple ID | The row reads "Purchase restored." and is gone the next time Settings opens | | |
| 97 | AX5: open a pause and wait 2 minutes | "This pause is used. Locking ends it early." over a pinned "Lock again" | | |
| 98 | AX5: open the purchase sheet | "Keep it" stays pinned; the price and footnote scroll | | |
| 99 | Open Tonight in the gap, after the lock and before bed (#119) | "Before bed" capsule under the pauses; the card once, with the minutes left until bed | | |
| 100 | Same, after bed, during a pause, or with Settings › Before bed's switch off | No capsule, no card | | |
| 101 | Breathe for 3 min with the silent switch on, then lock the phone | The tone is audible, keeps playing while locked, fades and stops at 3 min | | |
| 102 | Play a podcast, then start the tone | The podcast pauses; it may resume after the tone ends | | |
| 103 | A phone call, or unplug headphones, while the tone plays | The tone stops and doesn't come back; the sheet shows "Done" | | |
| 104 | Set the tone to 1 min in Settings, then breathe | It stops after 1 min | | |
| 105 | Open a helper, then foreground the next morning | That night's record has `"helper"`; the morning card, Your sleep and the sky are unchanged; no notification about helpers ever arrives | | |
| 106 | Tonight in the gap with Before bed's card, tap "Not now" | The card fades out over 200 ms in place; the time, dots, Pause, Before bed and the strip don't move | | |
| 107 | Text size xxxLarge (not an accessibility size), a card showing | The card is above the strip, under the bar, or after the state with the screen scrolling; it never covers the state, Pause, Before bed or the strip, and the state sits where it does without the card | | |
| 108 | iPhone SE or another 375-pt-wide phone, free nights with a card | The pill fits in the bar beside the gear (its segments may drop at large text); the card overlaps nothing | | |
| 109 | VoiceOver on Tonight with a card, swipe from the top | Settings, the pill, the state, the card, the strip | | |
| 110 | Reduce Motion on, dismiss a card | The same 200 ms fade | | |
| 111 | Edit Study a minute before it starts and keep the editor open until it starts | The note "Study is on until …" fades in over 200 ms above Delete; the card, Delete and Save don't move; Save reads "Save for after …" | | |
| 112 | The same, at text size AX5 | The note sits in the pinned bar above Delete and Save; the card doesn't move; the editor still scrolls above the bar | | |
| 113 | Tonight › Pause, tap "Pause for 10 min", wait 60 s | The sheet keeps its height through choosing, waiting and open; Pause, Cancel and Lock again sit on one line; only the content crossfades | | |
| 114 | Buy from the purchase sheet (sandbox), then again with Ask to Buy, then a failed purchase | The sheet keeps its height for "Every night is yours", "Waiting for approval" and "The purchase didn't go through"; the content swaps in place | | |
| 115 | Before bed › Breathe, let the tone end with the sheet open | "Stop the tone" becomes "Done" in the same place; nothing above moves | | |
| 116 | Set home from Tonight with a slow GPS fix | "Finding where you are" appears under the privacy line; when it goes, the map, the card and the privacy line don't move | | |
| 117 | Welcome at text size AX5 | The title starts at the top, the promise and offer scroll, and "Start my free nights" and Restore stay pinned at the bottom | | |
| 118 | Set the phone to 25 Nov 2026 (or any date with a known phase) and open Your sleep | The moon matches that night: full or nearly full on 25 Nov 2026 (full moon 24 Nov). A waxing quarter is lit on the right; with home south of the equator, on the left | | |
| 119 | Open Your sleep at 5 pm, 10 pm and 8 am | An amber glow at the horizon, almost none, then cool blue-grey; nothing animates between them | | |
| 120 | Tap near a lit star, then far from any star | A system popover points at that star with its date and "Locked … – …"; the far tap does nothing; at accessibility sizes it opens as a sheet | | |
| 121 | The morning after a night that ran, open Your sleep for the first time | The accent star brightens, then its new line draws from the star it joins; reopening shows it still, with no motion | | |
| 122 | The same with Reduce Motion on | One 200 ms crossfade of the star and its lines | | |
| 123 | On a landmark morning, tap share and Save Image | Photos has a 1080 × 1920 poster: evening sky, hills, moon, named figures, "30 nights locked", the date, "DUSK", and nothing else; no network prompt | | |
| 124 | Your sleep at AX5 | The sky keeps its height; the title is not truncated; the count sits on its own line; the cards below scale | | |
| 125 | VoiceOver on the sky | One element: "Your sky. 30 nights locked. 4 constellations: the Big Dipper, Cassiopeia, the Little Dipper, Orion." | | |
| 126 | Your sleep in light appearance, then scroll | The sky matches dark; only the land and page are pale; status text is white over the sky, and the bar takes the page colour once the sky has gone | | |
| 127 | Your sleep with 30+ nights: tap an empty part of the sky | Every name and line brightens in a 200 ms crossfade; nothing else moves. Tap empty sky again: they fade back | | |
| 128 | Names shown: switch to Tonight and back, then background the app and reopen | The names are faint again each time | | |
| 129 | Names shown: leave the phone untouched for 2 minutes | The names stay bright; nothing dims or pulses | | |
| 130 | Tap a star (e.g. Betelgeuse), then dismiss | Its popover opens and Orion's lines and name brighten; other figures stay faint. On dismiss, Orion fades back in 200 ms | | |
| 131 | Tap a star of an incomplete figure | Its lit lines brighten; no name appears | | |
| 132 | Before the first night (empty sky): tap the sky | Nothing changes | | |
| 133 | VoiceOver: focus the sky, then double-tap | It reads the label, then "Double-tap to show the names."; double-tap brightens them and the hint becomes "Double-tap to fade the names." | | |
| 134 | Show the names in the morning (from 5 am), evening (from 4 pm) and night (from 9 pm) | Every name is readable against the sky in each light, including any low near the hills | | |
| 135 | Install build N, finish setup, then install an older TestFlight build | Tonight still shows the night; the app does not return to Welcome (fails today if N added a stored enum case, #140) | | |
| 136 | Don't open Dusk for several nights while nights run, then open it | Every one of those nights appears in Your sleep and the sky | | |
| 137 | Revoke Screen Time in iOS Settings while the night is locked, then open Dusk | Note whether the shield lifts and whether the schedules survive; Tonight says Screen Time is off | | |
| 138 | Approve an Ask to Buy on the parent's phone while Dusk stays closed after the free nights | Note whether that night locks before Dusk is opened (#141) | | |
| 139 | Wake after a locked night and open Tonight before noon | The hero says "Apps lock at …"; last night's card fades in above the strip; the hero doesn't move when it comes or goes | | |
| 140 | Tap "OK" on the card, then relaunch | It fades out in 200 ms and doesn't come back that morning; the strip's start still opens it | | |
| 141 | At 3 pm, tap last night at the strip's left edge | A popover with the same card and no Edit; at AX5 a sheet that scrolls | | |
| 142 | Open Tonight after tonight's lock starts | No last-night stub on the strip and no card | | |
| 143 | The next morning | A new card for the new night, though yesterday's was put away | | |
| 144 | With Study on at 9 am | The card floats; the Study line stays under the state; offers wait | | |
| 145 | VoiceOver on the card, then on the stub | "Last night", "Apps locked from … to …" with any open stretch, the taps, then "Last 7 nights" and each night; the stub reads "Last night, Apps locked from …" | | |
| 146 | Install this build and finish setup, install the previous TestFlight build, then reinstall this one | Neither build returns to Welcome; blocks, hours, home, gap and last night's card match; after reinstalling, `state.json` is schema 3 with `state.v2.json` beside it | | |
| 147 | After a later build raises `minReader`, reinstall this build and change a block | Tonight says "This version of Dusk can't save changes…"; the change doesn't stick; the shield still follows the night | | |
| 148 | Replace `state.json` with garbage in the App Group (debug build), then open Dusk | Tonight keeps the night's hours and shows the recovery note; "Choose apps" opens the night's editor with the picker up; once saved, the note goes | | |
| 149 | Let a night run and don't open Dusk until noon, then share `nights.jsonl` from the activity log | That night's line has `"by":"monitor"`, `"record":2,"rev":1` and this build's `model_version`, once | | |
| 150 | On a Mac, attach to the Monitor at the sweep after a heavy night (50+ block-screen taps) | Peak memory stays under 6 MB and the night is recorded | | |
| 151 | Restart the phone and leave it locked through a sweep, then unlock and open Dusk | No free-nights reset; the iCloud copy's start is unchanged on another phone | | |
| 152 | Delete and reinstall Dusk after the free nights ended | Welcome offers the purchase, not new free nights | | |
| 153 | Update the app without opening it, and let a night run | The monitor's line names this build's artifact | | |
| 154 | Wake after a locked night and open Tonight before noon | A folded row above the strip: moon, "Last night", lock, "Locked 8 h 45 m" (the real length), chevron up; the hero is where it is in the evening | | |
| 155 | Tap the row, then tap the open card's header | The card grows up from the row over about 300 ms and its content fades in, with the strip and hero still; the header folds it back | | |
| 156 | Open it, switch to Your sleep and back; open it, lock the phone and come back | Folded both times | | |
| 157 | Reduce Motion on: open and close it | A crossfade; nothing slides | | |
| 158 | Open it and tap OK | It fades out and doesn't return that morning; the strip's start still opens the full card | | |
| 159 | A morning after a night with a pause; after an away night; after Screen Time off | "Locked" with the length minus the pause; the walking figure with "Away, nothing locked"; the hourglass with "Screen Time was off" | | |
| 160 | The 30th night's morning | The row shows the landmark's line; open, the card has the tile and Share, under the state with the screen scrolling if it doesn't fit; the hero stays put | | |
| 161 | VoiceOver on the row, folded and open; then AX5 | "Last night, apps locked …", "Collapsed" or "Expanded", and the hint; double-tap opens and closes. At AX5 the row wraps and nothing is cut off | | |
| 162 | Wake after a locked night with location set to While Using, then open Tonight before noon | The location note, then last night's row under it, nearest the strip; the hero is where it is in the evening | | |
| 163 | On that screen, tap last night's row, then its header | The note fades out and the card grows up from the row without covering the note's place or moving the state; folding brings the note back | | |
| 164 | With the heads-up not yet asked, open Tonight 70 min before the lock, then 50 min before | First the heads-up card; then no card, and the state hasn't moved | | |
| 165 | On a Monday the gap grew, open Tonight 30 min before the lock; then Tuesday at 8 am | Only Monday's card; on Tuesday, Monday's card with last night's row under it | | |
| 166 | In the gap with Before bed's card unanswered and home not set | Only Before bed's card | | |
| 167 | On a 375-pt phone (iPhone SE), a morning with a card and last night's row | Both fit above the strip, or sit under the state with the screen scrolling; the state never moves | | |
| 168 | Light chosen, outdoors in direct sunlight, auto-brightness on: open Tonight, Settings and the pause sheet | Every line is readable and cards show by their hairline; nothing is washed out; amber buttons read clearly | | |
| 169 | Dark (default), a dark room at minimum brightness: open Tonight, Your sleep and the pause sheet | No screen or sheet flashes bright; secondary text and empty pips are still readable | | |
| 170 | Light chosen, minimum brightness in a dark room | The page is warm grey paper, not white; the only bright points are iOS's tab bar and switch knob | | |
| 171 | Reduce White Point on at 80%, both appearances | Secondary text, chevrons, empty pips and the strip's dashed slots are still visible | | |
| 172 | Smart Invert on, with Dark then Light | Record how Dusk looks; if Dark turns white or the sky and photos invert, file a ticket to mark the sky `accessibilityIgnoresInvertColors` | | |
| 173 | Phone in light mode, Dusk on Dark: cold launch at night | The launch screen is dark (`#131210`), with no white frame | | |
| 174 | True Tone on under warm indoor light, Light chosen | Dusk's whites adapt as a reading app's do, slightly warmer than Settings | | |
| 175 | Increase Contrast on, both appearances, in Settings and Tonight | Text is darker in light and brighter in dark than with it off | | |
| 176 | Trigger a system alert (e.g. delete a block) | Its buttons are tinted Dusk's amber, not blue | | |
| 177 | Open last night's row, then fold it, at the default text size and at AX5 | One surface grows from the row and folds back to it; the header rides the top edge; the details fade in after the first 100 ms; the chevron turns half a turn; nothing overlaps or jumps; the state and strip don't move | | |
| 178 | Same, with a card above (e.g. the home offer) | The card fades out in place as last night opens and back as it folds; it never moves | | |
| 179 | Open last night's card on a landmark morning on the smallest phone, at the default size and at the largest non-AX size; scroll its details | The card grows up from its row and stays between the state and the strip; its header stays while the details scroll; the cut edge fades while more is below and not at the end; nothing goes under the tab bar; the state and strip don't move (D111) | | |
| 180 | Tap last night's row, then tap its header within 150 ms | The card turns back from where it is, smoothly, without restarting or jumping | | |
| 181 | Rows 177 and 178 with Reduce Motion on | The card snaps to size and its content crossfades over 200 ms; the chevrons crossfade | | |
| 182 | Pause: Pause for 10 min, then wait for the wait to end | Choosing → waiting → open: the old page fades at once and the new comes in, the sheet doesn't move, and a light haptic plays at each change | | |
| 183 | Let the regret line expire | It fades out over 200 ms and "pause used" fades in; nothing else moves | | |
| 184 | Purchase: restore with nothing to restore, then OK; Before bed: open a page, then Something else | Pages swap in place with no snap | | |
| 185 | Tonight's "Not now" on a card | It fades out over 200 ms in place; the state never animates | | |
| 186 | Open Your sleep for the first time after a new night; watch any countdown | The newest star brightens over 450 ms, then its lines draw, once; countdown digits roll each second without stutter at 120 Hz | | |
| 187 | Fresh install on an iPhone paired with an Apple Watch worn to bed for 2+ weeks: Start my 14 free nights → Use Apple Health | iOS's Health sheet lists Sleep only, read only (no write rows). Allow: "Your sleep" says "You usually fall asleep around … and wake around …" within 10 minutes of what the Health app's Sleep chart shows as typical; the footnote names the nights read | | |
| 188 | Same, on an iPhone with no watch and no sleep app (iOS 18+ writes no sleep alone) | After the sheet, "Your sleep" asks "When do you usually fall asleep and wake up?" with 10:30 pm – 7:00 am filled in and the plain line that Health has fewer than 7 recent nights; nothing reads as an error | | |
| 189 | Fresh install: Use Apple Health, then Don't Allow in iOS's sheet | The same asking screen as row 188; no second prompt. Later, Settings › Health › Data Access › Dusk shows Sleep off | | |
| 190 | Watch data with later Fri and Sat nights (e.g. 12:30 am – 9 am vs 11:15 pm – 7 am), at least 3 of them in the last 4 weeks | "Different on weekends" is on, weeknights and Fri and Sat nights rows hold each, and the footnote says Fri and Sat nights are later; the first Friday's lock starts 30 min before the weekend time | | |
| 191 | Welcome → Buy it now · $9.99, then cancel the App Store sheet; repeat and buy in the sandbox | Both times the flow continues to Fit Dusk to your sleep; after buying, Settings shows Purchased and Tonight has no free-night pill | | |
| 192 | Install the build before this one, set up, use it a night; install this build; open Dusk the next afternoon | Tonight's night is unchanged (same lock time, ends at wake); the "Fit Dusk to your sleep" card shows after last night's card is put away (or after noon). Start → the sheet: Fit Dusk to your sleep, then their own hours, then the time around sleep (before 30 growing to 60, or their gap if already 30 or more; after 15 growing to 30). Save: Tonight's lock moves; the strip shows a striped part after the moon | | |
| 193 | Same as row 192, but close and reopen Dusk twice that afternoon without answering | The card is there each time that day; answered or "Not now", it's gone for the day | | |
| 194 | Same as row 192, but "Not now" on three different days | The card shows once a day, never in the hour before the lock or during the night; after the third "Not now" it never returns and the night is exactly as before | | |
| 195 | After this build has written state.json (a new install: lock 30 min before sleep, 15 after waking), install the previous TestFlight build | Tonight shows the night and "This version of Dusk can't save changes. Update it in TestFlight."; the shield still follows the night as this build saved it, so apps stay locked until 15 minutes after wake; nothing goes back to Welcome. Reinstall this build: everything as it was | | |
| 196 | A new install with the default 15 minutes after waking: let a night run to wake | At wake the apps stay blocked; at wake + 15 min the monitor's `windowEnd → off` line appears and apps open. A pause asked in those 15 minutes counts against the buffer after (two such pauses in a week ease it by 15 at Monday noon) | | |
| 197 | The morning after a night with a watch, open Dusk after the watch has synced | Share night records from the activity log: the night appears twice, the later line with `"rev": 2`, `sleep_onset`, `wake`, `asleep_min` and `"sleep_source": "watch"`; the first line is unchanged | | |
| 198 | Settings › Sleep during the night: open After waking, choose None, Done, Save | Tonight's lock still ends at the old time; from tomorrow night it ends at wake; the row reads "None" at once | | |
| 199 | VoiceOver through onboarding's new screens | Fit: "Fit Dusk to your sleep", the line, "Sleep only. Nothing is written to Health.", "Use Apple Health". Your sleep: each time is read "Fall asleep, 11:20 PM" etc. The time around: two rows, "Before sleep, 30 min tonight, growing to 60" with a hint; in its sheet each stepper reads its title and minutes, and None its state. The picture reads "Apps lock at 10:50 pm, asleep 11:20 pm to 7:10 am, apps open at 7:25 am" | | |
| 200 | Look at the night picture, Ready, Tonight's strip and last night's card at arm's length | Before · sleep · after read as three parts: two striped ends of the same height either side of the solid bar with the moon, and the lock's start and end marked with their times | | |
| 201 | With flow #1 due, open Dusk 45 minutes before the lock, then again the next afternoon | No card inside the hour before the lock (the band's hour); the card is back the next afternoon | | |
| 202 | Delete Dusk, reinstall, open it; go through setup to Set home | No iOS prompt of any kind until a screen asks: Welcome, the setup steps and Screen Time's own screen show first; location is asked only on Set home, after Dusk says why. Then grant Always, force-quit, walk out of the home circle: the block lifts as before (D10) | | |
| 203 | Buffers growing: a week with at least 4 locked nights and at most 1 pause before sleep; don't open Dusk from Monday morning until after Monday's lock | The lock starts 15 min earlier than last week on Monday night; the activity log, opened Tuesday, shows `weekTurn` at about 12:01 Monday | | |
| 204 | As row 203, with the heads-up on | Monday's heads-up arrives once, 20 min before the new lock, not at last week's time | | |
| 205 | A week with 2 pauses before sleep, Dusk closed on Monday | Nothing blocks at last week's lock time; the lock and heads-up come 15 min later | | |
| 206 | As row 203, with notifications off in iOS Settings | No heads-up arrives; the lock still moves | | |
| 207 | Any day other than Monday | A `weekTurn` line around 12:01 each day; nothing else changes | | |
| 208 | Settings › Sleep: both buffers Fixed | A `weekTurn` line around 12:01 every day still: since D130 the noon wake runs every day (row 324) | | |
| 209 | Restart the phone Monday morning; first unlock at 12:10 | Monday's judgement still happens, with a `weekTurn` line at about 12:16 | | |
| 210 | Run a night; 10 minutes before sleep, ask for a pause and let it open; next morning share the night records | That night's line has `dusk.pauses_before` 1, `pauses_after` 0, `waits` 1, `waits_cancelled` 0 | | |
| 211 | During a night, start a pause's wait and cancel it within the 60 s; share the records | `dusk.waits` 1, `waits_cancelled` 1, `unlocks_used` 0 | | |
| 212 | Ask for a pause 5 minutes after waking, inside the buffer after waking | `dusk.pauses_after` 1 | | |
| 213 | Ask for a pause between sleep and wake | `unlocks_used` 1; `pauses_before` and `pauses_after` both 0 | | |
| 214 | Locked with 1 pause left, start a pause, then swipe the sheet down during the 60 s wait | Tonight still says apps are locked, with Pause and the dots unchanged; Pause reopens the sheet on the running wait; the dot empties only when the wait ends | | |
| 215 | Open a pause and watch the sheet for 3 minutes | The bar steps once a second and never glides; the regret note names a time and fades at it; "This pause is used. Locking ends it early." appears over Lock again, which doesn't move | | |
| 216 | With no pauses left, tap "Use a pause" on a stale block screen | The week shows as night dots from Monday, the nights to come dashed; VoiceOver reads each night by its day | | |
| 217 | Choose a pause with VoiceOver on | The dots read "2 of 3 pauses left this week. This uses 1 of 2 left this week." | | |
| 218 | The morning after a night with a pause, open last night's card | A pause glyph sits over the break; a night with a time away from home shows a break with no glyph | | |
| 219 | During the night, Settings › Sleep › Save with nothing changed | Nothing says a change is waiting | | |
| 220 | During the night, Only when I'm home › Use anywhere | The hero reads "You're home · Anywhere from the next night"; after the night ends the line is back to normal and the night runs anywhere | | |
| 221 | Buy in the sandbox: success, a failed card, Ask to Buy | Done, Try again and OK each sit exactly where Keep it was | | |
| 222 | Open Set home with location denied, then allowed | "Open Settings" and "This is home" sit at the same height | | |
| 223 | Restore on Welcome | The card turns to Purchased and "Set up Dusk" doesn't move | | |
| 224 | A landmark morning, at the default size and at AX5 | The tile shows last night's moon in its corner, clear of the shape | | |
| 225 | Edit a block with 5 apps; pick one more in Apple's picker | Three icons show; a newly arrived icon fades in and rises; icons already there don't move | | |
| 226 | With 4 other blocks, open Blocks and tap the group | Its rows fade in as the card grows; the chevron turns; New block and the limits stay put. With Reduce Motion, a crossfade | | |
| 227 | Open Blocks while Study is on | The group is already open; a tap folds it to "Study on until 5:00 pm" with a lock | | |
| 228 | Save an edit to a block that's on | Its row says "Changes apply at …" in amber with a clock until the block ends | | |
| 229 | With a watch and Health chosen, open Dusk the morning after a night, after the watch has synced | The row reads "Asleep … h … m" matching Health's sleep; the open card's times match Health's first and last asleep | | |
| 230 | Health chosen, no watch | The row reads "Locked …"; Your sleep shows Phone down by and the others, with "Health has no sleep for these nights…" | | |
| 231 | Skip Health at setup; the morning after the first locked night, open last night's card | "See how you slept" shows; it opens iOS's Health sheet (sleep only); after Allow, the card leads with sleep if the watch has it, and the link is gone. The next morning there is no link | | |
| 232 | Tap "See how you slept" and choose Don't Allow | Nothing breaks; Your sleep shows the Health-empty note; turning access on later in Health › Sharing › Apps › Dusk takes effect at the next foreground | | |
| 233 | VoiceOver on each card under Night by night | One sentence each: the name, the value, what it is, and the change | | |
| 234 | AX5 on Your sleep | Each card's tile sits above its text; nothing is cut off | | |
| 235 | Larger Text at the largest accessibility size; open Tonight while locked, while paused, and with Screen Time off | The time and the glyphs beside words grow together; the large mark is about twice its size; nothing truncates and the time doesn't move between states | | |
| 236 | VoiceOver on Tonight after the free nights end | The state is read as "Not blocking", then "Dusk is off", then the line, as one header | | |
| 237 | Open a Debug demo launch (`-TollDemo home-evening`) on a phone never asked for location | No location prompt appears | | |
| 238 | With personal timing on (from Tonight's offer or Settings › Sleep) and Health chosen: open Dusk on a Monday afternoon, at least 90 min before the lock; don't open it again until next Monday afternoon; export the night log | Tonight's lock time is the same every night Monday to Sunday; every night of that week, away or not, has `policy` "held", one `hold_start` (that Monday) and the same `action_offset_min` and `action_prob`; from the next Monday, until Dusk is opened, Tonight shows the person's own time | | |
| 239 | Mid-week, with a start held 30 min earlier, set the buffer before sleep to fixed 75 in Settings › Sleep (outside the night) | That night goes back to 75 min before sleep with no earlier start; the next opening draws again with −30 not allowed | | |
| 240 | With a start held, install the previous TestFlight build, open it, then reinstall this build | The previous build says changes can't be saved (minReader 5); after reinstalling, Tonight's lock is the week's start as before, with no new draw that week | | |
| 241 | Open Your sleep on Monday at about 11:50, then again after 12:05 | Before noon the change line is last week's judgement; after noon it may change once, then holds through Sunday while the values move nightly | | |
| 242 | Open Your sleep on two evenings in the same week | The change line is the same both times, even if a night between was unusual | | |
| 243 | Let Health's Sunday-night sleep arrive after Monday noon (open Dusk late on Monday) | The line may change once that afternoon, then holds for the week | | |
| 244 | Install the TestFlight build with TollReport | It signs and installs (Family Controls Distribution and App Groups on `com.advan.toll.Report`) | | |
| 245 | The morning after a night with some phone use in Sleep's hours, open last night's card | "Screen time after bed" shows a number at the card's foot; note how long it takes to appear and whether it ever stays blank | | |
| 246 | Same, on Your sleep | The same number in the row under the measures, before This week | | |
| 247 | Compare with iOS Settings › Screen Time for those hours (iPhone only) | About the same; note any gap, and whether it counts the buffers (it shouldn't) | | |
| 248 | Screen Time off for Dusk; or the evening after setup, before a first night has ended | No row on either screen | | |
| 249 | VoiceOver on the row, and AX5 | "Screen time after bed, last night, from Screen Time", then the number as "N hours N minutes"; at AX5 the number sits under the words, the hourglass grows, nothing is cut off | | |
| 250 | Tonight's heads-up offer, iOS not asked yet: tap Turn on, then Allow | The card fades to "Heads-up on" with tonight's time; OK removes it; it doesn't return | | |
| 251 | Same, but tap Don't Allow | "Notifications are off for Dusk" with Open Settings; it opens Dusk's page in iOS Settings; coming back, the card is gone | | |
| 252 | Turn on, Allow, then lock the phone and reopen without tapping OK | The answer is gone (shown once) | | |
| 253 | Edit Study during its hours | The switch is on, dimmed, "Can be turned off after 5:00 pm"; it can't be moved | | |
| 254 | Study off; during its hours switch it on and Save | Its apps stay open now; Blocks shows the next start; at the next start the shield comes on | | |
| 255 | Study on, outside its hours: switch it off and Save | Its row shows the dashed tile, grey title and "Off"; nothing locks at its next hours | | |
| 256 | Settings › Activity log, in light | No white card; the page and cards match Settings | | |
| 257 | Ready at AX5 | Only Done stays pinned; the free nights' segments and footnote scroll with the content | | |
| 258 | Scroll the open card's details, fold it, open it again | It opens at the top of its details, with no visible jump on folding | | |
| 259 | With the card's details fitting (no landmark, large phone), drag on the open card | Nothing scrolls or bounces inside it; the page behaves as before | | |
| 260 | At AX5, open last night's card, scroll to its end and tap OK | OK ends the card and the card is put away; the header shows only "Last night" and the chevron | | |
| 261 | At AX5, edit a block that's on, and let a block come on mid-edit | Only Save is pinned; Delete block and the note end the page; the note fades in at the end and nothing above it moves | | |
| 262 | Health chosen; on the afternoon after the 7th night ends since setup, open Tonight | The card "Learn what helps your sleep" with "See how" and "Not now"; it isn't there the afternoon before, and never within an hour of the lock (D112) | | |
| 263 | Skip Health at setup; open Tonight after 8 nights | No timing card; Settings › Sleep shows "Needs your sleep from Apple Health" with "Use Apple Health" | | |
| 264 | Tap See how, then Turn on | The sheet closes and the card is gone for good; at least 90 min before the lock, this week's start is drawn; if it is held away from your own time, the line under the time says "30 min earlier (or later) this week, to learn what helps" and the time sits exactly where it does on other evenings | | |
| 265 | Tap See how, then Cancel | The card stays offered that day and comes back on a later day | | |
| 266 | Tap "Not now" on three different days | It never shows again and timing stays off; the switch is still in Settings › Sleep | | |
| 267 | With a start held earlier, turn the switch off in Settings › Sleep and Save (outside the night) | That night is back at your own time and Tonight's reason line is gone; the row reads "Some weeks, up to 30 min earlier or later" | | |
| 268 | Inside the night with a start held earlier, turn the switch off and Save | Tonight's lock holds until the morning; the next night is back at your own time | | |
| 269 | VoiceOver on Tonight during a held week | The header reads "Apps lock at, 9:30 pm, 30 minutes earlier this week, to learn what helps your sleep, At home…" | | |
| 270 | Install a v2 build over a v1 build with personal timing on and some nights recorded; open Dusk | No crash; `model.json` names `sleep-model.v2` and is rebuilt from the night log; Tonight's start this week is unchanged (D113) | | |
| 271 | Then reinstall the v1 build and open it | No crash; Tonight shows its lock, and personal timing goes on drawing or falls back to your own time | | |
| 272 | Personal timing on, Health chosen, over the first four weeks | No insight is shown before 28 nights with Health's sleep | | |
| 273 | With Health on, open Your sleep on Monday after 12:00 before the watch has synced Sunday night; let it sync, then open Dusk again | The week's lines may change once (a line appears, or the minutes change) and not again that week; How steady reads "± N min" as before (D114) | | |
| 274 | iPhone SE, at the default size and at the largest size below the accessibility sizes, a morning with the home offer above last night's row: open last night, scroll its details, fold it | The offer fades in place. The open card takes exactly the offer's and the row's room under the state, with "OK" and the fold in its header; its details scroll inside, the cut edge fading while more is below. The state, the band and the strip don't move, and the strip can be reached by scrolling the page (D115) | | |
| 275 | iPhone SE at that largest size: edit a block while it's on; tap Name and type | Only "Save for after …" is pinned; Delete block, then "… is on until …", end the page. Nothing moves between the bar and the page while the keyboard is up | | |
| 276 | iPhone 17 at the same size: the same | The bar holds the note, Delete block and Save, as before | | |
| 277 | AX5, Settings › Sleep with helpers on: change Breathing tone with − / +; then with VoiceOver, swipe up and down on it | "Breathing tone · 3 min" has no broken word, and the − / + sit under it. VoiceOver reads one adjustable row with the minutes; the change applies on Save | | |
| 278 | AX5: edit a block inside its hours | The switch sits under "Can be turned off after …", dimmed; VoiceOver reads "On, Can be turned off after …", dimmed | | |
| 279 | iPhone SE, AX5: Tonight › Settings › Sleep | The tab bar leaves with the push. Only Save is pinned, about 15% of the screen. The first screen shows the title, its line and the whole "10:30 pm – 7:00 am"; scrolled to the end, "Learn what helps your sleep" ends above Save (D117) | | |
| 280 | Then change Fall asleep and tap Save; open it again and tap Back | Save returns to Settings and the tab bar comes back. Back also brings it back and changes nothing | | |
| 281 | iPhone 17, default size: Settings › Sleep | No tab bar. Save sits just above the home indicator, as in the block editor; the night picture, the hours and the buffers show above it | | |
| 282 | iPhone SE, AX5: tap Fall asleep's time and, if a keypad shows, type a time | Save is still the bar's only button; nothing appears, leaves or changes places. Dismissing the keypad puts Save back at the bottom | | |
| 283 | VoiceOver in Settings › Sleep | The back button reads "Settings". Save is the last element, after the timing row; no tab bar items are read | | |
| 284 | Personal timing on, fewer than 28 usable nights: open Your sleep and scroll under the measures | "Dusk is still learning what helps your sleep, from N nights so far…" with the timing glyph; no "What Dusk found" (D118) | | |
| 285 | On a phone whose model shows an insight, open Your sleep | "What Dusk found" sits under the sky, before Night by night, with the value, the sentence and the range; VoiceOver reads it as one element | | |
| 286 | The same phone, in a week whose start settled on the insight: open Tonight in the evening before the lock | The line under the time reads "30 min earlier (later) this week, from what Dusk found", one line at the default size; the time sits where the learning line had it | | |
| 287 | Force-quit and reopen Dusk in that week | The found wording shows from the first frame, with no swap from "to learn what helps" | | |
| 288 | Turn personal timing off in Settings › Sleep and save | The learning footnote goes; an insight already shown stays on Your sleep; Tonight's reason is gone from the next night | | |
| 289 | Fresh install, online: Welcome | "7 nights free", one row of seven segments, "Then <App Store price> once…", "Buy it now · <price>" (D121) | | |
| 290 | Fresh install in Airplane Mode: Welcome; then Airplane Mode off and bring Dusk to the foreground | First "Then one purchase…" and "Buy it now", no number anywhere; then the price appears in place and nothing moves | | |
| 291 | Change the purchase's price in App Store Connect (sandbox), then relaunch | Welcome, the sheet, Settings and the Off card show the new price with no app update | | |
| 292 | Each evening of the free nights, Tonight's pill | "Night 1 of 7 free" … "Last free night tonight" on night 7; Settings' segments match | | |
| 293 | Morning after night 7, unbought, Health chosen | Off, "Your free nights ended this morning.", "Turn Dusk back on · <price> once, for good"; no other card, no last night's row, no personal-timing card all day | | |
| 294 | Same morning, buy from the Off card | "Every night is yours"; after Done, last night's row with "7 nights. The Big Dipper is in your sky." (if all ran) and no timing card; the next morning the timing card shows | | |
| 295 | TestFlight phone whose trial began 8+ nights ago: install the update without opening Dusk, then open it | Note whether a heads-up still fires that evening and whether the night locks (it should not). After opening: Off; the purchase sheet's facts and Your sleep's dots cover the first 7 nights | | |
| 296 | TestFlight phone on night 3 under the old build: update | "Night 3 of 7 free"; the free nights end after night 7 | | |
| 297 | Settings: tap Privacy, then Contact | Privacy opens https://dusk.alders.dev/privacy/ (the policy, its date matching `docs/privacy.md`); Contact opens Mail to dusk@alders.dev | | |
| 298 | Airplane Mode: open the purchase sheet ("One purchase"), tap Keep it | Keep it dims briefly, then "The App Store didn't answer" with the grey wifi-slash tile, Try again and Not now; no Apple payment sheet, nothing charged. Settings › Activity log's top line: "… · App Store lookup · …" with StoreKit's error or "no product returned" (D122) | | |
| 299 | TestFlight before the purchase is set up in App Store Connect: tap Keep it, then open Settings' activity log | "The App Store didn't answer", not "The purchase didn't go through"; the newest log line reads "… · App Store lookup · no product returned" or StoreKit's error | | |
| 300 | Purchase sheet opened offline ("One purchase"); Airplane Mode off; tap Keep it | The price replaces "One purchase" in place, and Apple's payment sheet follows | | |
| 301 | Without a purchase on the Apple ID, in Airplane Mode: Restore purchase on the purchase sheet, then in Settings; then open the activity log; then Airplane Mode off and Try again | Each says "The App Store didn't answer" with the grey wifi-slash tile, "Check you're online, then try again in a minute.", Try again and Not now; never "No purchase found" (#201). The log shows "… · App Store restore · …" with StoreKit's error. Online, Try again turns the same page into "No purchase found" in place | | |
| 302 | Dawn (D123), iPhone with OLED, wired charger: Start dawn at bed, leave it face up all night | Black all night, nothing lit but other apps' banners; the rise starts 30 min before the night ends and reaches full; full light holds 30 min, then the phone auto-locks. Note the battery % and whether iOS showed Optimized Battery Charging | | |
| 303 | The same on a MagSafe charger | As 302. Note whether the phone felt warm in the morning and whether the rise ever held (thermal) | | |
| 304 | The same unplugged from 100% | Note the battery % at the night's end: the cost of a night of Dawn. If it reaches 20%, Dawn stops and last night's card says so | | |
| 305 | Auto-Brightness on, a lamp switched on and off in the room during the dark part and during the rise | Dusk's brightness holds; if iOS moves it, write down when | | |
| 306 | Low Power Mode on, then Start dawn | The screen stays awake all night as in 302 | | |
| 307 | During the dark part: tap; then hold Hold to leave for 1 s and let go; then hold 3 s | The time shows 10 s and fades; letting go early keeps Dawn; 3 s returns to Tonight dim (at most 10%, D134), not the person's daytime brightness, with Auto-Lock back | | |
| 308 | During the dark part: swipe home; open Dusk in the morning | Dawn stopped; last night's card says Dawn stopped at the time, Dusk was closed | | |
| 309 | A call comes in during the dark part, and later the Clock alarm rings during the rise | Each shows over Dusk; after each, Dusk is in front again and Dawn goes on where the clock says | | |
| 310 | Remind me at bed on: wait for bed; tap the banner | The banner comes at the lock plus the gap; the tap opens the start sheet | | |
| 311 | VoiceOver on: Start dawn, then swipe to the Dawn screen and use Leave dawn | Reads the time, dawn's start and Leave dawn; the action asks to confirm, then returns to Tonight | | |
| 312 | iPhone SE (2nd or 3rd generation) or iPhone 11 | No Dawn offer, no Start dawn; Settings › Dawn says the screen can't go fully dark | | |
| 313 | Start dawn with the phone on a stand on its side, each way round; tap; turn it upright while the words show; lay it flat and tap; let the morning come on the stand (#207) | The time, Dawn at…, and Hold to leave read upright each way; turning the phone turns them at once with no animation; flat, they stay as last stood; the morning's time and Done read upright; the black and the glow look as in portrait; Hold to leave still works | | |
| 314 | A Study block made earlier, started by its hours with Dusk closed; open one of its apps (#218, D127) | "Blocked until" its end, e.g. "Blocked until 5:00 pm"; "This app is blocked during Study. N of 3 pauses left this week."; a book over the dots. Never "for the night" | | |
| 315 | Save a new block whose hours began 10 minutes ago, then open one of its apps at once; then edit a block whose hours ended earlier today so they began 10 minutes ago, Save, and open one of its apps | Both as 314, with that block's name and end | | |
| 316 | The night locked: open a blocked app, then a blocked website in Safari | "Blocked until 7:00 am" (the night's end), "This app is blocked for the night." / "This site is blocked for the night.", then the pauses; a moon over the dots | | |
| 317 | Phone attached to a Mac, Console filtered to subsystem `com.advan.toll`, category `shield`, while doing 314 to 316; then once more just after a restart, before unlocking (a blocked app from Control Centre or a notification, if one opens) | No "state unreadable" line while unlocked. If there is one, the block screen reads "Blocked" / "This app is blocked." with no count and no dots: write down when, since the plain read was meant to cover it | | |
| 318 | Screenshot the block screen in 314 and 316 (iOS 26) | "Never mind" is a deeper amber capsule (about #8A5D1E) with a white or near-white label that reads easily; sample the capsule and the label: the label is at least 4.5:1 on the capsule. "Use a pause" is light grey on iOS's grey capsule, at least 4.5:1. Note the colours iOS drew for the page, both capsules and both labels | | |
| 319 | "Use a pause" at the default text size, then at the largest Larger Text size (Settings › Accessibility › Display & Text Size) | One line at the default size. At the largest, note whether either button wraps or is cut; if "Use a pause" wraps at the default, D127's next is "Pause" | | |
| 320 | Breathe for 3 min, with headphones and then on the speaker (#221, D129) | A soft held chord whose pitch never moves: louder with each in-breath, softer with each out-breath, quiet but not silent between; no click when it starts, at Stop or at its end | | |
| 321 | Night's end at 7:00 am (wake plus the buffer after waking). Switch the phone off at 6:50 and on at 7:30, unlock, and open a blocked app at once; then leave it until 9:05 (D130) | If the app is still blocked at 7:30, the block screen reads "Blocked" and "This app is blocked. N of 3 pauses left this week.", never "Blocked until 7:00 am". By 9:02 at the latest (the sweep's end) it opens without a tap; the log shows `sweepEnd → off` then. Write down when it first opened | | |
| 322 | Night's end at 7:00 am. Restart the phone at 6:55 and don't unlock it until 7:30; then open a blocked app straight away, without touching the block screen (D130) | The app opens: a wake after the end lifted the shield before the unlock. If it doesn't, note the time it does and the log's lines from 7:00 to 9:05 | | |
| 323 | Sleep 10 pm to 7 am at home and an Evening block 7 pm to 12:30 am. Restart the phone at 2:00 am (as an overnight update does) and don't unlock it until 2:45; Evening's sweep ends at 2:31 (D130) | Blocked apps are still blocked after the unlock: a wake that can't read the state lifts only when no window holds now, by DeviceActivity's names or `windows.json`. Nothing in the log between 2:00 and the unlock. Also the plain case: restart at 1:00 with Sleep alone, unlock at 1:20, still blocked (as row 4) | | |
| 324 | An ordinary morning, then the next noon (D130) | `windowEnd → off` at the end, `sweepStart = off` a minute later, `sweepEnd = off` 15 minutes after that (the sweep's warning) and again 2 hours after `sweepStart`; a `weekTurn` line around 12:01, with both buffers Fixed too. If the 15-minute `sweepEnd` is missing, the sweep's warning doesn't fire on a repeating schedule: write it down | | |
| 325 | Nothing locked, at 3 pm: set the clock to tomorrow 6:59 am (Settings › General › Date & Time, Set Automatically off), open Dusk, set it back to automatic, open Dusk again; that night, check the lock. Again with tomorrow 10:00 am on a Study weekday, opening Dusk twice before setting it back. Another night: during the lock, set the clock back an hour at 6:30 am (D130) | The night still locks at its start each time, and Study is off once the clock is back. Night three: note when blocked apps open, at the real end, an hour later by the clock, or only at a tap on the block screen | | |
| 326 | After setup, remove Dusk's Screen Time access in iOS Settings in the afternoon, give it back, then open Dusk; phone on a Mac with Console filtered to subsystem `com.advan.toll`, category `schedule` (D130) | Note any "starting w.…" and "starting s.…" lines on opening: they say iOS had dropped the schedules and Dusk put them back. That night locks at its start with Dusk closed | | |
| 327 | Force-quit Dusk in the afternoon and don't open it for 3 days, then 7: once with Background App Refresh off for Dusk, once with Low Power Mode on all day and night (D130; rows 5, 6 and 136) | Each night `windowStart → on` at its start and `windowEnd → off` at its end with Dusk never opened. Note any night that didn't lock | | |
| 328 | Update to the build with D130 from the one before, phone on a Mac with Console filtered to category `schedule`; open Dusk twice | On the first opening, one "starting s.…" line per set of hours (the two-hour sweep replacing the 15-minute one); none on the second | | |
| 329 | Restart the phone at 10:00 pm, before the lock, and leave it locked without unlocking until 7:30 am; open Dusk at 8:00 (D130) | Tonight shows "Last night didn't lock. Dusk has set it up again." with the moon, and no last night's row; the note stays until that evening's lock, then goes. Last night's dot is hollow | | |
| 330 | After the free nights unbought: the morning after night 7, open Dusk, then wait a day; then buy. Separately, delete a block that has its own place (D130) | Off: no `windowStart`, `sweepStart` or `weekTurn` lines from that morning on, and iOS Settings › Privacy & Security › Location Services shows no recent use by Dusk the next day. After buying, away from home: the night doesn't lock at home's time until you arrive (CLMonitor reports the place afresh once it's watched again; if the night locks away, write it down). At home, it locks with Dusk closed. The deleted block's place: no recent location use from it, and Dusk takes 20 places again | | |
| 336 | Fresh install, the morning after the first night: "Not now" on the heads-up card. Then Settings › Dawn › Remind me at bed on → Allow. Wait for the evening (#226, D132) | Dawn's reminder comes at bed; no heads-up arrives, that night or any after. Settings › Heads-up is off; the heads-up card doesn't come back | | |
| 337 | Another fresh install: don't answer the heads-up card; turn on Dawn's reminder and Allow; open Tonight the next calm morning | The heads-up card shows though iOS already allows notifications; Turn on goes straight to "Heads-up on" with no iOS prompt, and that evening's heads-up comes | | |
| 338 | TestFlight phone with a build from before this one, heads-up on and arriving: install this build, open Dusk | The heads-up stays on in Settings and still comes that evening; no heads-up card | | |
| 339 | TestFlight phone from before this build that never answered the heads-up card and turned on Dawn's reminder: install this build, open Dusk | Settings › Heads-up is off; no heads-up that evening; Tonight offers it again on a calm morning; Dawn's reminder still comes | | |
| 340 | Heads-up on, Dusk closed: let tonight's heads-up arrive, then before the lock make the lock later (Monday's "Keep 15", or move the night's start 30 min later) | No second heads-up that night; the next night's comes 20 min before its new lock | | |
| 341 | Heads-up on: change the night's start 30 min later an hour before the heads-up, then close Dusk | One heads-up, 20 min before the new lock | | |
| 342 | Dawn and its reminder on: in the gap before bed open Dusk, start a helper, and leave Dusk open 2 minutes; then close it | Dawn's reminder still comes at bed that night | | |
| 343 | Home set with Always, heads-up on, Dusk closed: leave home before the heads-up's time and stay away past the lock | No heads-up that night, and nothing locks | | |
| 344 | As row 343, then come home before the next evening with Dusk still closed | The next evening's heads-up comes on time | | |
| 345 | Home set with While Using location only, heads-up on: be away at the heads-up's time | The heads-up comes, and the night locks on its hours (D37) | | |
| 346 | During the free nights, in the afternoon: Settings › the price link opens the purchase sheet; then the same at the largest Larger Text size (#227, D133) | "Not now" sits beside "Restore purchase" under Keep it, the same size; it closes the sheet and nothing changes. At the largest size Restore purchase scrolls under the terms and Not now is under Keep it | | |
| 347 | A new install, Airplane Mode on: Welcome › Buy it now | "The App Store didn't answer" over Welcome, with Try again and Not now; Not now (or a swipe down) goes on to Fit Dusk to your sleep. Again with Airplane Mode turned off before Try again: Apple's payment sheet | | |
| 348 | A new install with an Ask to Buy child account, if one is at hand: Welcome › Buy it now, then Ask | "Waiting for approval" over Welcome, "You can use your free nights until then."; OK goes on to Fit Dusk to your sleep. Approve on the parent's phone later, with Dusk open: the purchase shows in Settings | | |
| 349 | A new install: Use Apple Health, change Before sleep's start on The time around your sleep, Continue to Allow Screen Time, then swipe Dusk away in the app switcher and open it again | Allow Screen Time, not Welcome; Back shows the same times, Health's line and the changed buffer | | |
| 350 | Continue the install in 349: allow Screen Time, pick apps, swipe Dusk away before Continue, open it. Then turn Screen Time off for Dusk in iOS Settings, swipe it away, open it. Finally finish with Done, swipe it away, open it | First the apps step with the apps picked; then Allow Screen Time; at the end Tonight, never setup again | | |
| 351 | At 11 pm: during the free nights with the night locked, Settings' Free nights row; after them (Off), Tonight's card. Then the same after the night's end | At 11 pm no price in Settings (the night's count stays) and "Turn Dusk back on" without its price on Tonight, which still opens the purchase sheet. After the night's end, the price is back in both | | |
| 352 | A phone where Dusk has never asked for location: Tonight's "Only when I'm home" card, or Settings' Home row | The map opens with no prompt; "Find my location" is the button; tapping it shows iOS's prompt; While Using draws the circle | | |
| 353 | Restore an iCloud backup of a set-up phone to another iPhone (or erase and restore the same one), then open Dusk | If the night's apps didn't come across: Tonight's note "Dusk can't read your night's apps on this phone. Choose them again." with Choose apps, and Blocks' night says "Choose apps again"; choosing them clears both. If they came across, note whether a blocked app is blocked that night: a selection that reads back but no longer shields can't be seen by the check | | |
| 354 | Heads-up on; turn off Dusk's notifications in iOS Settings; open Dusk in the afternoon | "Notifications are off for Dusk" with Open Settings and Turn off. Turn off: the card goes and Settings' heads-up switch is off. Repeat, then Open Settings and allow them: the card goes, the heads-up stays on | | |
| 355 | iPhone SE, the largest accessibility text size: Ready, What keeps you up? and the night's apps (Blocks › the night › Apps) | Ready's footnote ("The first few nights may feel harder…"), the apps step's "A blocked app says when it opens…" and the category line ("Leave out anything you need at night…") read whole when scrolled to; Done and Continue stay pinned | | |
| 356 | Own brightness at about 80%, Auto-Brightness off, a dark room: Start dawn; during the dark part tap and hold Hold to leave 3 s; read Tonight; then lock and unlock (D134) | Tonight comes back dim, readable in the dark with no flash; Auto-Lock is back. After the lock and unlock, the brightness is the person's 80% again. Note whether 10% is too dim or too bright | | |
| 357 | During the rise, about 15 minutes in: swipe home, open another app (D134) | The home screen and the app are at the person's own brightness, not Dawn's. Note whether it changes before the home screen shows, as it goes, or only once the phone locks; if only at the lock, iOS ignores brightness set as the scene goes inactive: write it in D134 | | |
| 358 | In the morning's full light: swipe home (D134) | As 357: the person's own brightness, not full | | |
| 359 | During the dark part: swipe home; then, another night, swipe up into the app switcher and back to Dusk (D134) | Home: the home screen dim (at most 10%), not the daytime brightness and not black. Switcher and back: Dawn goes on, black at the lowest, and the phone doesn't lock by itself after the Auto-Lock time | | |
| 360 | During the rise: pull down Control Center and let it go; then wait past the Auto-Lock time (D134) | While Control Center is up the brightness is the person's own; back on Dawn it's Dawn's again within a few seconds, the rise goes on, and the phone doesn't lock by itself | | |
| 361 | Buffer before sleep growing; a calm week (the lock ran 4 nights, at most 1 pause before sleep). Open Dusk on Monday after 12:01 (#229, D135) | Monday's card: "This week, apps lock 45 min before sleep", then the week's dates Monday to Sunday, tonight's lock time (the same as the hero's) and "Up from 30 after a calm week"; "Keep 30 every night" and OK | | |
| 362 | Tap "Keep 30 every night" in 361; open Settings › Sleep; let the next week be calm too and open Dusk the next Monday afternoon | Settings shows the buffer before sleep Fixed at 30; the next Monday no card and the lock still 30 min before sleep. Choose Grows with you and Save: the week's row says when it can grow | | |
| 363 | As 361 but with the heads-up on and Dusk not opened all Monday | The heads-up 20 min before the new lock: "Apps lock in 20 min", then "… · 45 min before sleep, was 30". Tuesday's heads-up has no "was" | | |
| 364 | Personal timing on, Health with a watch's sleep. Open Dusk on Monday at 9 am, then again after 12:01 | No week's start drawn at 9 am (the hero says N min before sleep). After noon, a start away from your own shows a card with the timing glyph: the lock's minutes, the dates from Monday to Sunday, tonight's time and "30 min earlier than your own time, to learn what helps"; OK puts it away until the next week's start. A start at your own time shows no card | | |
| 365 | Health chosen on an iPhone with no watch or sleep app (or Health's sleep access turned off in Health › Sharing); 8 nights after setup | No "Learn what helps your sleep" card on Tonight; Settings › Sleep's row says it needs sleep in Apple Health on 5 of the last 14 nights, with no switch | | |
| 366 | Settings › Sleep with the buffer growing, then with a week's start held; Larger Text at the largest size; VoiceOver on Monday's card and the week's row; on an iPhone SE | The week's row under the buffers: the week's dates, why, and "Can grow to … from Mon …, if this week is calm". Each card and row reads whole at the largest size without cutting; VoiceOver reads the title then the detail as one element | | |
| 371 | Upgrade with a pause open: on the build before D136, pause the night (10 min) with Study also on; install this build during the pause; open the blocked apps (#237, D136) | Every block's apps stay open until the pause's 10 minutes are up, then both blocks lock again on time with Dusk closed; Tonight shows the night's count one lower than before the pause | | |
| 372 | After 371, with the night on and Study off: open an app the night blocks; then, the next morning after the night ends, open it again | Locked during the night, open in the morning: no shield is left behind in the old shared store, and none in a block's store after its block ends | | |
| 373 | An Evening block (9 pm to midnight) and the night both on, one app in both, one only in Evening. On the Evening-only app's block screen, Use a pause; wait it out (D136) | The sheet says "Pause Evening for 10 minutes?" with Evening's dots and the chips (Night, Evening); after the wait the Evening-only app opens; the app in both stays locked ("Locked until 7:00 am … for the night") | | |
| 374 | As 373, but pause the night from Tonight | The night-only and shared apps open; the Evening-only app stays locked, its block screen naming Evening and Evening's own count | | |
| 375 | Study on alone, its pauses set to 2 a week, 2-minute wait, 15 minutes. Pause it twice through the day | The wait is 2 minutes and the pause 15, ending on time with Dusk closed (the 'door' interval's warning); after the second, Study's block screen has no "Use a pause" and says "No pauses left. They come back Monday."; the night's block screen still shows 3 of 3 | | |
| 376 | Night set to None in its block editor, outside the night. During the night open a blocked app; open Tonight | Block screen: "This app is locked for the night. No pauses for this block." with only "Never mind"; Tonight shows no dots and no Pause | | |
| 377 | During the night, change the night's pauses from 3 to None, or None to 5, and Save | Save says it applies after the night ends; tonight's count stays as it was until 7:00 am, then the new one | | |
| 378 | Study on, the night off: Tonight's line. Tap its Pause; after the wait, swipe the sheet away | The line reads "Study on until 5:00 pm", Study's dots and Pause; while paused "Study paused until …" led by the pause glyph, with Lock again; Lock again within 2 min gives the pause back (the dots refill) | | |
| 379 | A day block running into the night's lock (e.g. Evening to 11 pm, lock from 10:15): pause Evening at 10:20 pm; then on Monday after noon open Dusk | The night stays locked through Evening's pause; Monday's buffer judgement doesn't count it (Settings › Sleep's week row and Monday's card show no change caused by it) | | |
| 380 | While Evening's pause is open (as 373), look at Tonight | The night's state stays "Apps locked until …" without Pause (one at a time); Evening's line reads "Evening paused until …" with Lock again | | |
| 381 | Larger Text at the largest size, VoiceOver on: Tonight with Study on, Study's block editor scrolled to Pauses, and the sheet with chips; on an iPhone SE | Study's line stacks its words over the dots and Pause without cutting; VoiceOver reads "Study on until 5:00 pm", "3 of 3 pauses left for Study", "Pause the lock". The steppers read their value ("None", "2 minutes"); the chips read "Pause Study" with the count and Selected | | |
| 382 | Delete a block that had a pause used this week; add a new one with the same kind | The new block starts with its full count; nothing of the deleted block's supply shows anywhere | | |
| 383 | Two day blocks on at once (Study and Work), both with pauses left: Tonight's Pause, then the chips | The line reads "2 blocks on until …" with one Pause; the sheet picks one, the chips change it; only that block's apps open | | |
| 384 | Restart the phone during a day block's pause, and leave it locked until the pause's end has passed; unlock | That block locks again at the first wake after unlocking; other blocks were never lifted | | |
| 385 | Downgrade to a TestFlight build before D136 after setting the night's pauses to None | The older build only reads the file ("changes can't be saved" on Tonight) and offers no pause it would charge wrongly; reinstalling this build keeps None | | |
| 386 | Helpers on, a 30-minute gap. Open Dusk just after the lock; note where the big time sits; leave Tonight open past bed, when Before sleep goes. Another night with Dawn on, open it just before the lock and watch Start dawn arrive (#238, D137) | The big time doesn't move when Before sleep goes or Start dawn arrives; only the row under it changes | | |
| 387 | During the free nights, a Study block on at 11 am: look at the bar; tap the pill; VoiceOver on it. Then after Study ends (D137) | While Study is on: "Night N of 7 free" with its segments and no chevron; a tap does nothing and it doesn't dim; VoiceOver reads the words with no hint. After: the chevron is back and a tap opens the purchase sheet | | |
| 388 | During the free nights, at night: locked at home, then away with home set (D137) | The pill shows the free night both times, as a label; no way to the price anywhere on Tonight | | |
| 389 | The morning after the first night, home not set: "Not now" on "Only when I'm home?"; watch for 10 s; open Dusk the next days (D137) | "You can find it in Settings later." fades in where the card was, stays about 6 s, fades out; nothing else moves. The home card never comes back; Settings has Only when I'm home | | |
| 390 | As 389 with VoiceOver on; then switch to Your sleep and back | The note is spoken as it arrives and stays while Tonight is up; after coming back it's gone | | |
| 391 | Heads-up offer: Turn on, allow; watch Tonight. Again on another install with VoiceOver on. Again, and swipe home within 6 s (D137) | "Heads-up on" with its time and no button, gone after about 6 s with a 200 ms fade. VoiceOver: spoken, and it stays until Tonight is left. Swiped home: gone on return | | |
| 392 | OLED iPhone: Dawn's offer, Turn on (D137) | "Dawn is on · Tap Start dawn at night." with no button, fading after about 6 s, as 391 | | |
| 393 | An install from before #144 (flow #1 due): "Not now" on "Fit Dusk to your sleep"; open Dusk on the next three days. The same for "Learn what helps your sleep" with Health's sleep (D137) | The note as in 389. The card never returns; Settings › Sleep has the hours and buffers, and the personal timing switch | | |
| 394 | The words (D137): open a locked app at night, one during Study, and a locked website; Tonight's Pause; the pause open; Settings' How it works; Blocks › a block's Apps row | "Locked until 7:00 am", "This app is locked for the night." / "This app is locked during Study." / "This site is locked for the night."; "Pause the lock for 10 minutes?", "Locked apps open for 10 minutes when the wait ends."; open: "Locks again at …", "The locked apps are open until then."; "A pause opens locked apps…"; "Apps to lock". No "blocked" anywhere. Rows 27, 94, 236, 314 and 316's words read "locked" now | | |
| 395 | iPhone SE, the largest accessibility text size: Tonight locked in the gap with Dawn on, then the confirmation and the note (D137) | The state starts just under the bar and keeps its place as capsules come and go; the row's capsules, the band and the strip don't overlap; the screen scrolls if it must | | |

## Unknowns (spec §5)
| # | Check | Result |
|---|---|---|
| 1 | During a block, with Phone, Messages and Clock not on the blocklist: receive and place a phone call; an alarm rings; Emergency SOS screen opens (do not complete a call) | |
| 2 | During a block, an app inside a blocked category is blocked; the door can open it through "Choose app" in Apple's picker | |
| 3 | Region enter and exit timing with the app closed; after restart; force-quit; Low Power Mode; airplane mode (scenarios 2–7) | |
| 4 | `windowStart → on` appears for scenario 1 with the app closed (the monitor read the home flag) | |
| 5 | Exact location prompts, in order, and when the Always prompt appeared | |

Also note: which system apps (Phone, Messages, Maps, Clock, Settings, Safari) stay open without being on the list, and whether websites in Safari are blocked.
