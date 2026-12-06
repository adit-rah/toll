# UX audit, December 2026

Design review of every screen on `main` at `c12e478`, read as a first-time user would meet it. Sources: the dark renders of all 99 demo scenarios at the default size on iPhone 17 (`render.yml`), their `ui.json` trees, every string in `Copy`, and the ledger (D1 to D125) checked against itself. Light and AX5 were not re-read; November's audit covered them and the fixes here change words, not layout, except where a row says otherwise.

Quoted words in "Before" columns are as they were on `main`; D127 has since changed "lock" to "block" throughout.

Each finding is judged by the house rules: the attention check (D105: the most important thing is seen first), the wordless test, one word for one concept (D74), one symbol for one concept (D57), steady screens (D86, D87), and whether the screen says what the system is doing.

**Severity:** P1, a user would misunderstand or get stuck. P2, friction. P3, polish.

## Changed in this pass (D126)

| # | Where | Before | After | Why it moved |
|---|---|---|---|---|
| 1 | Tonight, home set, away, before the night (P1) | "Starts in 2 h 5 m" under the start time | "Starts in 2 h 5 m, if you're home" | The big time promised a lock that only comes at home. The condition was shown only when it was already met ("At home · starts in"). Spec §7 has these words. |
| 2 | Tonight while a pause's wait runs with its sheet closed (P1) | Unchanged: "Pause" capsule, no sign of the wait | The capsule becomes "Opens in 0:42" with the wait's hourglass, counts down, and reopens the sheet | The wait keeps going after leaving the sheet (D-1) and the sheet says so, but nothing then showed it. A person who swiped away could not tell whether the wait was running or cancelled, and tapping "Pause" again looked like starting over. |
| 3 | Fit to your sleep (P2) | "Dusk reads your past sleep from Apple Health to suggest your hours. It never leaves this phone." | "If a watch or sleep app records your sleep in Apple Health, Dusk reads it to suggest your hours. It stays on this phone." | "It" could be Dusk, Health or the sleep. And the main button fails silently for anyone with no watch: an iPhone alone writes no sleep, which the next screen admitted only after the system sheet. Now the condition is said before the choice. |
| 4 | After-waking sheet (P3) | "…It grows the same way." | "…It grows a step after a week with few pauses." | "The same way" pointed at a sheet the person may never have opened. |
| 5 | Welcome, free nights used (P3) | "It ended Nov 13 on this phone." | "They ended Nov 13 on this phone." | The title is "Free nights used"; "It" had no referent. |
| 6 | Dawn's start sheet (P2) | "Sleep Focus keeps other apps' notifications off the screen." | "With Sleep Focus on, other apps' notifications stay off the screen." | The old line was a promise Dusk can't keep for someone who doesn't use Sleep Focus. |
| 7 | Tonight's home card (P2) | "Your night starts when you get home, not before." | "Out late? Apps stay open until you're home." | The old line described the mechanism. The new one says who it is for and what they get, which is what an offer card is for. |
| 8 | Tonight, Screen Time off (P2) | Mark "Screen Time is off", line "Nothing blocks tonight", card "Screen Time is off for Dusk. Nothing can be blocked." | Card: "Dusk needs Screen Time to block your apps." | The screen said the same fact three times and the remedy once, on a button. The card now gives the reason for its button. |
| 9 | Your nights (the night's editor on Blocks) (P2) | Clock tile, "Hours", fields "FROM" and "UNTIL" | Moon tile, "Sleep", fields "FALL ASLEEP" and "WAKE UP" | These two times are the person's sleep, not the lock's hours (the lock is wider by both buffers, as the line under them says). Settings › Sleep names the same two fields "Fall asleep" and "Wake up"; one thing had two names. |
| 10 | New block's footnote (P3) | "During these hours, at this place, these apps won't open." always | "at this place" only when a place is chosen | With Anywhere chosen the sentence named a place that wasn't there. |
| 11 | Settings (P2) | One group, "Is everything working?", holding checks and preferences; Sleep fourth | "Your night" first (Sleep, Only when I'm home, Heads-up, Dawn), then "Is everything working?" (Screen Time, Location, Last night) | The heading asked a question that four of its seven rows didn't answer. People open Settings to change something; the rows that only report follow. Replaces D123's placement of the Dawn row. |
| 12 | Setup, the time around your sleep (P2) | Rows: "30 min tonight, growing to 60" | "Blocked from 10:00 pm · 30 min tonight, growing to 60"; "Open at 7:15 am · …" | The news on this screen is when apps lock and open. It was only in the picture's 11 pt end labels, while the sleep span the person had just entered was the largest thing (D105). |
| 13 | You're set (P3) | "3 pauses a week, 10 min each" | "You can pause 3 times a week, 10 min each" | First mention of a pause, as a noun with no verb: it didn't say a pause is something you do. |

## The ledger disagreed with itself

Each of these was a conflict between two recorded decisions. The founder settled them on 2026-12-06 (D127 to D129).

| # | Conflict | Settled as |
|---|---|---|
| 1 | Two verbs for one state: D75's "Apps lock at / locked until" against "blocked, blocking" on the block screen, the pause sheet, How it works and the listing (D74: one word, one concept). | **Blocked, everywhere.** "Lock" is left to the phone's own lock. A test enforces it. |
| 2 | One count, two meanings, two glyphs: "You chose sleep over a locked app 4 times" (a win) on the morning card and purchase sheet, "Reaching for your phone" (fewer is better) on Your sleep (D57). | **Fewer is better.** "You reached for a blocked app 4 times", one glyph. |
| 3 | Dawn's reminder "at bed" fired at the time D97 made the moment the person falls asleep. | **When apps are blocked.** |
| 4 | Welcome's "Your nights, phone-free." against its own body and D75. | **"A quieter phone at night."** |
| 5 | "Buy it now" on Welcome (D97) against P-5 and D33 (no prompt to buy before the free nights end). | **P-5's rule is withdrawn:** paying is said upfront. |
| 6 | Away and blocked looked alike on Tonight: both a 64 pt morning time (D75, D105, D106). | **Away has no big time.** |
| 7 | Last night's card had "OK" beside its chevron: two closes with different results (D91, D93). | **"OK" is gone.** |
| 8 | Decided, not built: D65's one-tap rating; D121's purchase sheet led by the person's nights. | **Built:** D129. D128's rating was built, then withdrawn by the founder as friction; last night is read automatically instead (D130). |

Still open: "night ends" is the block's end on Tonight and waking in Dawn's words, and the night's name drifts ("Tonight", "Your nights", "Your night", "Sleep"). Spec §1, §3 and §7 still describe the product before D27 and D65; "as amended" covers it, but a cold reader meets the old product first.

## Recommended, not done

| Where | Finding | Recommendation |
|---|---|---|
| Tonight's pauses (P3) | "2 of 3 left this week" has no noun until the capsule beside it. | "2 of 3 pauses left this week" when there is room. |
| "Before sleep" capsule (P3) | A noun among verb buttons (Pause, Start dawn, Lock again). | A verb, for example "Wind down". Founder's wording. |
| "Only when I'm home" (P3) | First person in a second-person app. | "Only at home". Founder's wording. |
| Monday's card (P3) | Amber is on "Keep 15" (go back), where amber elsewhere is the card's own offer. | Amber on the change being offered. |
| Welcome (P3) | The offer card's moon tile; Settings uses the gift for the same free nights. Empty segments nearly vanish in dark. | One glyph; raise the empty segment's contrast. |
| You're set (P3) | The lock and open times appear three times (title, picture, rows). | Keep the rows, drop the picture's end labels here. Deliberate in #144, so not changed. |
| Blocks (P2) | The night's card shows the sleep span; other blocks show locked hours. The pauses footnote and the "Sets of hours" limit show when neither is in play. | The night's card shows its locked hours; the limit appears from 6 of 8. |
| Pause sheet, none left (P3) | The week's dots show nights locked, not pauses. | Remove; they answer a question the sheet didn't raise. |
| Purchase (P3) | "Keep it" has no "it" on a first read. Off's main action is a row, not a button. | "Keep Dusk"; a button (design §2.6). |
| Settings (P2) | No row for the night's apps: changing them means Blocks › the night › Apps to block. | An Apps row under "Your night". |
| VoiceOver (P2) | How it works reads the raw image name; the privacy tile is labelled "Block". | Label or hide both. |
| Settings › Dawn | The tab bar shows over a pushed screen. | Known, #207. |

## Looked at and kept

- **The pause sheet's order and words.** Wait first, cancelling is free, the count is beside the button, "Lock again" returns the pause. It reads in order and nothing is hidden.
- **The block screen's main button is "Never mind"** and the pause is the quiet one. The way out is offered but never the default.
- **No message on the block screen about why the person set this up.** A reminder at that moment reads as a lecture and the screen has one job.
- **The hero's eyebrow system** ("Apps lock at", "Apps locked until", "Paused until"): the big time never has to be guessed at.
- **One card at a time on Tonight** (`TonightBand`): the state is never pushed down by offers.
- **The sky.** It is the one place the app is allowed to be beautiful without a number, and it is honest: a star is a night.
- **Trend arrows mean better or worse, not up or down**, so colour is never the only signal.
- **The purchase sheet's failure pages**: each says what happened and what is true now.
- **The helpers' content** and the timing consent sheet: both say what will happen and how to stop it.
- **Sleep found in Health**: the title says what Health found while the rows show what is set. It repeats, but the two can differ after an edit, so the repeat carries information.
