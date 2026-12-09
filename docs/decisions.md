# Decisions and findings

MVP spec §13: "Otherwise decide, record it in `docs/decisions.md`, and continue." Newest last. **Open** marks one waiting on the founders.

## Decisions

**D1. Hollow out in place, not a fresh project** (2026-11-17). The repo, Xcode project, bundle ids, App Group, Xcode Cloud and render pipeline stay; everything in spec §2 "Out" is deleted. Family Controls (Distribution) approval is per bundle id, so a new project would mean asking Apple again. Toll's domain logic (gate, waits, sessions, blocks) is deleted, not adapted: the new rules differ enough that a clean `TollCore` is smaller than a bent one.

**D2. Minimum iOS 26.5** (2026-11-17). From 26.5 the block screen opens the app directly (`ShieldActionResponse.openParentalControlsApp`), so there is no notification route, no notification permission, and the permissions screen stays at the spec's two. Excluded: phones that cannot run iOS 26 (XS, XR).

**D3. One stacked branch per build step** (2026-11-17). `claude/sleep-s<N>-<name>`, each from the previous, one pull request each (spec §12). Merge in order.

**D4. Design foundations move to `docs/design.md`** (2026-11-17). Toll's design doc §2 carries over (spec §7). Its motion table named Toll's screens, so the table is rewritten for this product's moments under the same rules; anything not in it has no motion.

**D5. Report extension removed** (2026-11-17). Spec §2 drops insights and charts, and the trial-ended facts come from the transition log. Removing a target is the one edit to `project.pbxproj` the pivot needs; adding files still never touches it.

**D6. `TollData` stays as the app-only services package** (2026-11-17). No third-party code (spec §9): GRDB, Sentry and TelemetryDeck are gone, so the project has no remote package dependencies. It keeps the Keychain and will hold location and StoreKit, which extensions must not link.

**D7. Trial form: stated in full, starts at once** (2026-11-17; founders). Welcome states the whole deal before anything else ("Seven nights free. Then $24.99 once, or it switches off. No subscription."), and the seven nights start when setup finishes, with no store sheet. Guideline 3.1.1's documented route is a $0 non-consumable named "7-day Trial", and an app-run trial is a review risk. If review objects, the trial start moves to that item's `purchaseDate`. Only `TrialClock` changes; every screen and the night counting stay. The trial start is kept in the Keychain so a reinstall does not reset it (P-4).

**D8. Without location, the window alone decides** (2026-11-17; founders). Guideline 5.1.1(ii): "Paid functionality must not be dependent on or require a user to grant access to this data." What the purchase pays for is the app's function, not location. If location is denied, set to Approximate, or held at While Using, `homeCheck` is `windowOnly` and the block runs every night in the window wherever the user is. Always with Precise turns the home check back on. Setup's location row offers "Continue without location" after a denial; Screen Time still has no skip.

**D9. What the purchase sells** (2026-11-17; founders). Guideline 4.10 lists Screen Time APIs among things apps "may not monetize". The product is the combination: blocking tied to the sleep window and to being home, with the door. Review notes (step 10) say so.

**D10. Home uses `CLMonitor` with Always and a `CLServiceSession`** (2026-11-17). Only Always relaunches a terminated app for region events. From iOS 18, Always is effective only while the app holds a `CLServiceSession`, which can only start in the foreground and is recreated on each background launch. `startMonitoring(for:)` is marked for removal; `CLMonitor` replaces it. Region monitoring needs Precise location.

**D11. Shared state is a coordinated JSON file, not App Group defaults** (2026-11-17). The app and three extensions write it; `UserDefaults` caches per process and gives no read-modify-write across processes. `state.json` and `transitions.jsonl` in the App Group, under `NSFileCoordinator`.

**D12. During a block, time is read through a monotonic anchor** (2026-11-17). B-4 asks that a clock change never holds the block into the morning; D-7 says there is no way to end the night. Reading the wall clock alone breaks one or the other. While a block is on, "now" is the wall time at the last reconcile with the block off plus the monotonic time since, within one boot. Setting the clock back cannot hold the block past the real morning, and setting it forward cannot end it early. Outside a block the wall clock is accepted as it is. After a restart there is no anchor and the wall clock decides.

**D13. A block only starts for a night that began after the last night end seen** (2026-11-17). This covers B-4's clock and travel cases: a clock set back after the morning, or a flight west into a window that already ended, does not block again. It also means a window edited in the morning to cover the present takes effect tonight, which matches "Changes apply after tonight's block ends".

**D14. A second schedule, the sweep, starts a minute after the window ends** (2026-11-17). Its start and end each reconcile, so one missed `intervalDidEnd` does not leave the block on (B-4). The block screen's buttons also reconcile, so the first tap on a stale block lifts it.

**D15. The log records every wake, not only changes** (2026-11-17). Monitor, region and block-screen wakes are logged even when nothing changed, so late and missing callbacks show in the device protocol. Launch and foreground are logged only when they change the block. The log keeps the last 2,000 lines.

**D16. A trigger screen stands in until setup and Status exist** (2026-11-17). Step 2 must hand over an installable build. Its strings sit in `Copy.Trigger`, apart from the spec's copy. Removed in step 8 (D25).

**D17. Categories chosen for keep-open cannot be kept open** (2026-11-17; superseded by D27). `.all(except:)` takes app and site tokens only. A category picked in the keep-open picker is shown as "not kept open" for now; step 4 decides the setup wording.

**D18. Spec §6 as built** (2026-11-17, step 3). Same shape as the suggestion, with these changes: the sweep schedule after the window (D14); `CLMonitor` with an Always `CLServiceSession` in place of `startMonitoring(for:)` (D10); the window-only mode (D8); a monotonic clock anchor during a block (D12). Door activities follow in step 6. Device results may still change any of this.

**D19. Status's state line is the screen title; the gear opens the trigger screen until Settings** (2026-11-17, step 5). The state is the one question Status answers, so it takes the title position every screen shares. "You're away" shows only inside the window; away in the day says when tonight starts. A block whose end has passed is never shown as blocked. Status rereads the shared state every 20 s while open, because extensions change it.

**D20. The door's stored expiry is the end of its 15-minute interval** (2026-11-17, step 6). DeviceActivity intervals are at least 15 minutes, so the door's 5 minutes are a usage threshold inside one (spec §5). Its interval starts when the wait ends, so the interval start opens the door and the threshold closes it. If both callbacks are missed, the next reconcile after the interval end closes it (D-2). Someone who opens the app and does not use it gets up to 15 minutes, never more. The app's own timer opens the door at the end of the wait as well, in case the monitor is late.

**D21. Unlocks are spent at opening and refilled by night ends** (2026-11-17, step 6). The state keeps the number spent, the run of clean nights, the last night end counted and the last spend. A night counts when it ends, whether or not the user was home, like the trial (P-2). A spend inside it resets the run, and seven in a row return one, up to the maximum. Returning an unlock with "Lock again" (D-4) also restores the previous spend time, so that night stays clean.

**D22. The door sheet opens when "Open" was tapped on the block screen in the last two minutes** (2026-11-17, step 6). The block-screen extension records the tap and the app shows the sheet over Status. The system picker cannot be limited to one app, so anything but exactly one app is asked again ("Choose one app."). While a door is waiting or open the sheet stays up; leaving the app changes nothing (D-1).

**D23. Entitlement is worked out in every reconcile** (2026-11-17, step 7). The state holds the trial start (copied from the Keychain) and whether the purchase is owned (copied from StoreKit). Each reconcile, in the app or an extension, decides `entitled` from them, so the trial ends at the seventh night's end even with the app closed. The trial counts night ends after setup; a setup inside a window makes that night the first. The purchase is the non-consumable `com.advan.toll.full`; StoreKit's `Transaction.updates` covers Ask to Buy, refunds and other phones.

**D24. The trial-ended facts come from the log, and the block screen is counted by its taps** (2026-11-17, step 7). The system draws the block screen without telling the app, and its configuration extension may not write. So "times the block screen came up" counts taps on its buttons, the closest thing the app can see. Nights blocked at home are the distinct nights with a block turned on. Unlocks used is a running count kept with the supply, with returned unlocks taken off.

**D25. Settings replaces the trigger screen** (2026-11-17, step 8). The trigger screen (D16) is gone; the log moved to Settings. The sleep window, home and keep-open rows edit the draft: a held edit if one is waiting, else what is in force. The rows' line, "Changes apply after tonight's block ends", is always shown, as spec §7 has it. The privacy policy URL and the support address come from `Base.xcconfig` (`TOLL_PRIVACY_URL`, `TOLL_SUPPORT_EMAIL`); while empty, their rows are hidden. The founders fill them before review.

**D26. Store text and policy are drafts for the founders** (2026-11-17, step 10). `docs/app-store.md` holds the listing, the review notes, framed per D9 and D8, and the purchase's name. `docs/privacy.md` is the policy page to publish. Both say `[Name]` where the product name goes. The policy needs a support address, and its published URL goes into `TOLL_PRIVACY_URL`.

**D27. A blocklist, not "everything except"** (2026-11-18; founders). The thesis: buy back your sleep by blocking the few apps that eat it, when you are home at the time you sleep. Most apps are harmless, so the user picks what to block, and everything else stays open. This replaces spec §3's keep-open list, §5's "everything except" shielding and setup screen 5.
- **The block:** the shield names the chosen apps and sites and shields the chosen categories with `.specific`.
- **The 50-item limit:** spec §5 says iOS refuses more than 50 individual apps and sites, so setup and Settings refuse a longer list and suggest a whole category. A list cannot be emptied either.
- **The door:** it lists the blocked apps by their system names to tap. An app inside a blocked category is not on that list, so "Another app" opens the system picker for it. Its exception is `.specific(categories, except: [app])`.
- **Unknowns:** spec §5's unknowns 1 and 2 (calls, alarms, Messages) matter less now. They are blocked only if the user picks them.
- **Copy:** setup 5 reads "Which apps should be blocked at night?" / "Pick the few you lose time to. Everything else stays open."

**D28. An upgrade from Toll clears what Toll left** (2026-11-18). TestFlight testers upgrade in place, and nothing in this app would otherwise touch Toll's state. Every launch clears the following; each step does nothing once done.
- Toll's shield store (`blocks`), whose always-on blocks would otherwise stay up for good.
- Its DeviceActivity schedules (`block.*`, `session.*`, `checkin`). The monitor also stops any schedule that is not one of ours when it fires, instead of reading it as the window.
- Its App Group files (`gate-state.json`, `spool.jsonl`, `tokens.json`).
- Its `toll.sqlite` database.
- Its Keychain session token and device id.

**D29. Multiple blocks** (2026-11-19; founders, from the design canvas). Sleep plus blocks like Study, each with its own apps, place, weekly hours and days; unlocks are shared; at most 40 apps and sites across all blocks. This supersedes spec §2's "multiple places or schedules" and "insights" exclusions. The model and rules are in `docs/architecture.md`.

**D30. Layered inside the app** (2026-11-19; founders). There is no server, but the app is split like one: a pure domain, an application layer that turns commands into state and effects, ports, adapters for Apple's frameworks, and screens that read snapshots. See `docs/architecture.md`. Package names keep the Toll prefix until the name is final.

**D31. The door is 5 minutes on the clock** (2026-11-19). iOS never reports live usage, so "5 minutes of use" (D-2) could not be shown or counted down. The door's DeviceActivity interval (15 minutes, the minimum) warns at the door's minutes, which wakes the monitor on time with the app closed. That gives a real countdown, and the stored expiry stays as the fallback. Supersedes D20.

**D32. Block screen buttons follow Opal** (2026-11-19; founders). Primary "Never mind" closes; secondary "Unlock in Dusk" opens the app at the door.

**D33. Selling during the trial** (2026-11-19; founders let engineering set the direction). Never at night. During the day a quiet "Night 5 of 7 free" pill; on the last day, "Last free night tonight" opens the purchase sheet when tapped. After the trial Home stays useful and shows one card to turn it back on. P-5 is relaxed to allow exactly that.

**D34. Price $9.99 once** (2026-11-19; founders). Conversion comes first. Supersedes the spec's $24.99.

**D35. Working name Dusk** (2026-11-19; founders). Shown name, copy and docs say Dusk; bundle ids stay, to keep the Family Controls approvals.

**D36. Dark first, switchable** (2026-11-19; founders). Default dark; Settings → Appearance: Dark · Light · Match iPhone.

**D37. Without location, every block runs on its hours alone** (2026-11-19). D8 extended to all blocks: the paid function must not depend on location (5.1.1), so a block with a place behaves as if the user were there. Home says so as a fact, with "Fix in Settings".

**D38. "Try it" is dropped** (2026-11-19; founders).

**D39. Whole categories don't count toward the 40** (2026-11-20; design reply). Apple limits a shield to 50 apps and 50 sites; categories are a separate list with no such limit. The 40 counts apps plus sites across all blocks; a category shows as "Whole category".

**D40. A time window is one start-and-end pair** (2026-11-20; design reply). Days don't change the count, and blocks with the same hours share one window, because each distinct pair is one DeviceActivity window and one sweep (20 monitored at most). At 8, "New block" is off and the Hours sheet refuses a change that would make a ninth.

**D41. The door knows the app from the block screen** (2026-11-20; design reply, Door · from the block screen). "Unlock in Dusk" records which app the block screen was showing (the shield action may write to the App Group; the shield configuration may not); a site goes to the picker, since the door opens apps only. The door then opens with that app chosen: "Open for 5 minutes?", "Start the wait", "Choose a different app". Apple's picker can't be limited to one app, so picking two, or a whole category, asks again.

**D42. The privacy line** (2026-11-20; design reply, founders to confirm). Place search and the map go through Apple Maps, so "Nothing leaves your phone" is not strictly true. Settings and the purchase sheet say "No servers. We never see your data"; Onboarding-Home says "Location only tells blocks whether you're there. We never see it."

**D43. Built to the boards** (2026-11-20; founders). Screens match the canvas's spacing, sizes and positions. SF Pro replaces the boards' Inter at the same sizes, weights and line heights, without their letter spacing; Apple's controls keep Apple's shape; small phones and large text scroll with the main button pinned. Where a board can't be built as drawn, engineering says so to the design team before building something else.

**D44. Times read "10:30 pm"** (2026-11-20). The phone's 12- or 24-hour setting decides the format; English sets "am" and "pm" lowercase as the canvas does, and Home's block rows drop ":00" when both ends are whole hours ("9 am – 5 pm").

**D45. Up to 8 blocks** (2026-11-20). The canvas draws seven blocks on Blocks · 8 time windows; the time windows are the limit that bites (D40), so the block count only stops runaway lists. Was 6 (D29).

**D46. Home's This week counts Sleep nights and "Never mind" taps, and its third number is the unlocks** (2026-11-20, #44). The chart is "by night", so only lines with Sleep among the blocks on count; a day block's taps and wakes belong to Insights. The block screen's two buttons now log apart: "Never mind" is `blockScreen`, the one tap that counts as being stopped (amends D24); "Unlock in Dusk" is `doorAsked`. A night away from home or after the trial is named ("away", "off") and left out of "N of M"; a night Sleep was due at home and didn't run is a dash and counts. The latest night with data is amber: last night until tonight's block comes on. The ▲▼ change is gone from Home (trends need more weeks, so they belong in Insights). The third column, held empty for Apple's "screen time after bedtime" tile, shows "2 of 3 · unlocks left", with "One returns after N more nights without using any." under the card while one is spent (spec §7); Apple's tile gets its own row once its report extension exists. Home reads the whole log (2000 lines) instead of the newest 200.

**D47. The door's dead ends** (2026-11-20, #47). Starting, cancelling or locking the door answers the ask, so the sheet closes instead of offering the same app again. The two-minute window after "Unlock in Dusk" only opens the sheet; once open it stays until answered, dismissed or the block ends. At 0 unlocks the door isn't offered (D-5): the block screen drops "Unlock in Dusk" and Home drops "Open one app". The block screen's subtitle carries the supply ("2 of 3 unlocks left.", or none left and when one returns). The door refuses an app no active block names, unless a block that's on blocks a whole category (FamilyControls can't say which apps a category holds); nothing is spent. Door-FromShield gains "Not now" under "Choose a different app" (the board's 464 pt sheet grows by one 44 pt row). "Open it from your Home Screen." sits under "Locks again at …". Still for the founders: whether a daytime unlock should reset the nightly refill.

**D48. Screen Time off is said, and the pill stays with the location card** (2026-11-20, #45). With Screen Time off for Dusk after setup, nothing can block, so Home stops claiming it: the hero reads "Screen Time off · Not blocking · Turn it on to block tonight.", the strip is dashed, "Open one app" goes, and a note card in the location card's place says "Screen Time is off for Dusk. Nothing can be blocked." with "Turn on". Turn on asks again and opens Settings if iOS doesn't show the prompt; Settings' Screen Time row does the same when off. The trial pill no longer gives way to a card: both show, the card 12 pt under the pill, so people without Always still see "Last free night tonight" (D33). The card's link reads "Change in Settings", the setup words (D37). Still for the founders: whether nights with Screen Time off count toward the free seven.

**D49. The free week is its seven nights, and it stands still** (2026-11-20, #48). The purchase sheet's "Your free week" and, after the trial, Home's card (retitled "Your free week") count the trial's seven Sleep nights only, with This week's rules (D46), so the facts on day 20 are the facts on day 8. Before, both showed the rolling week, which ran down to "0 of 7" within a week of the pause. "Unlocks used" is the unlocks kept in those nights: a door that opened while Sleep was on, less one locked again within the regret time (D-4), read from the log; it replaces "1 of 3", which was the supply. `TrialSummary`, unused, is gone. During the trial, Ask to Buy's pending sheet says the free nights continue; Settings' free nights read "Night 5 of 7", the pill's words. Still for the founders: whether away nights should count toward the seven.

**D50. Setup promises only what this phone has left** (2026-11-20, #46). Ready says "if you're home" and "At home" only with Always and Precise, the engine's rule (D37); with While Using it shows the Ready · Anywhere board, as Home will. Welcome and Ready read the trial start kept in the Keychain (P-4): a phone whose free week ran out sees "Free week used · It ended Nov 12 on this phone. $9.99 once, no subscription.", a button reading "Set up Dusk", and on Ready "The free week ended Nov 12. Blocks start after the $9.99 purchase."; a trial still running counts from its real start. Restore on Welcome no longer moves on silently: nothing found shows "No purchase found"; found, the card reads "Purchased" and Ready drops the price. "Not now" on the Always screen goes straight to the apps, since its label says the consequence; the location-off screen stays for Never and Approximate. The Permissions row says "Approximate" for approximate location. Still for design: whether Screen Time should come before the map, so the map owns the location prompt alone.

**D51. Blocks say how they really run** (2026-11-20, #49). While location isn't usable (D37), a block with a place runs on its hours wherever the user is, so its rows on Home and Blocks say "Anywhere" in place of the place's name, and the editor says under Place: "Location is set to While Using, so Study runs 9 am – 5 pm wherever you are." with "Change in Settings". A delete or edit held until the block ends (B-3) shows on its rows: "Deleted at 5:00 pm", "Changes apply at 5:00 pm". The delete sheet for a block that's on says "Study is on until 5:00 pm. It's deleted then; until then its apps stay blocked." with "Delete at 5:00 pm", and Save on any block that's on reads "Save for after 5:00 pm". Sleep's two rules read "Weeknights" and "Fri and Sat nights". "New block" names whichever limit is reached. Still for design: a name field; for the founders: whether a place-bound block other than Sleep should wait for Always instead of running everywhere, and an on/off switch per block.

**D52. The sleep model: Python in `datascience/`, a pure Swift package for the phone** (2026-11-20; founders' model spec "Dusk internal: sleep model spec"). Built as the spec lays out: a reference model, a simulator, a replay harness and an exporter in Python (`datascience/README.md`), and `ios/Packages/SleepModel`, which decodes the exported artifact, updates one person's 4 numbers a night, chooses the block start for people who opted in, and states the one insight. The weights are exported, committed and reviewed as a diff; nothing runs Python at build time. Where this differs from the spec, and why:
- **The artifact check runs in CI, not as an Xcode build phase yet.** The app doesn't link the package, and build phases live in `project.pbxproj`, which we don't edit by hand. `ios/scripts/check-model-artifact.sh` (schema and checksum, sed and shasum only) runs in `model.yml` and `ios.yml`; it becomes the build phase when the app links the package.
- **The logged chance is exact.** The spec draws one w and picks the earliest start, then estimates that start's chance from 1,000 draws. We estimate each start's chance from the 1,000 draws, mix in the 10% floor (p' = (1 − K·floor)·p + floor), and pick with one more uniform. The start is chosen with exactly the logged chance, which off-policy evaluation needs.
- **The artifact has three fields the spec doesn't:** `forgetting` (D53), `context.late_home_within_min` (60: "got home late" means home less than an hour before planned bedtime; no arrival on While Using location means not late), and `insight.zero_test_interval` (D53). The version is `sleep-model.v0`; the spec's `v3` was a placeholder.
- **The SleepModel package has its own tests**, beyond spec §11's list. They replay the Python fixtures, as the model spec's parity harness requires. On Linux they match bit for bit; CI also runs them on macOS against Apple's maths library, to 1e-9.
- **The insight's sentence isn't in the package.** It returns the numbers; the words go in `Copy.swift` when a screen shows them (CLAUDE.md: strings live there).

Still owed by the app (the spec's "App side owes the data side"): one night record per night, including `action_prob` and `model_version`; the records in the transition-log export; Apple Health access (internal doc decision 2, the founders'); linking the package, with the build phase; and keeping the records so a new base can rebuild each person's state (`SleepModel(artifact:nights:)` does the rebuild).

**D53. The model's pass criteria: what passed, and one that needs the founders** (2026-11-20). Run with 2,000 simulated people per scenario and 10,000 for safety (`datascience/reports/criteria.json`; tuning in `datascience/reports/tuning.md`).
- **Tuned v0:** σ 30, prior sd 20 on all four numbers, forgetting 0.99, floor 0.10, clip ±90 min. Every pass mark the spec can be held to holds with these values.
- **A stricter test for zero than for the range shown.** As specced, an insight shows once the 90% range is clear of zero. Checked every night, that told 22% of people in the null scenario about an effect that wasn't there; the mark is 5%. The 90% range is still what's shown, but the insight now waits until a 98% range is clear of zero (`zero_test_interval`): 2.8% in tuning, 3.7% in the full run.
- **"Median person gets an insight by night 28" can't be met** by any setting tried. About 30 minutes of night-to-night noise and roughly 20 usable nights by night 28 resolve only effects larger than about 15 minutes, and more exploration costs sleep without learning faster. CI reports this check as waived instead of failing on it. Proposed replacement, for the founders: "at least half of people whose true effect is 15 minutes or more get an insight by night 56, and no more than 5% under the null". The simulator already reports it by effect size (`figures/insights-by-effect.png`). It holds today at 56%, and CI reports it next to the spec's.
- **The plan itself is rarely chosen.** With the start's effect modelled as a straight line, a draw always favours one end (30 minutes earlier or later), so the plan wins only through the floor or a person's limits: about 22% of nights, even where the start does nothing. That costs no sleep in the simulator (null: 0.0 min), but people will see their start move most nights. If the founders want the plan to be the default until the model is sure, that is a policy change (e.g. a larger floor on 0 only), and it should be tuned here first.

## Findings for spec §5 (desk research, 2026-11-17; device checks pending)

| # | Unknown | What Apple's docs and staff say | Device check |
|---|---|---|---|
| 1 | Calls, alarms, SOS during an "everything except" block | `.all(except:)` leaves Phone, Messages, FaceTime, Maps, Clock, Settings, Find My and Health unshielded "by design" (Apple DTS, forum 793613). Alarms are system; SOS is not an app. | Pending |
| 2 | Messages blocked by default? | Reported not shieldable by `.all()`, so it stays open without being on the list. | Pending |
| 3 | Region wake within 2 min | Docs: "within 3 to 5 minutes on average", and relaunches are throttled to one per 3–5 min. Force-quit still relaunches (Apple engineer, forum 818908), with one unanswered report that iOS 26.4.2 broke it. After a reboot, nothing until first unlock. Needs network. | Pending — the spec's 2-minute pass mark is likely to fail on exit/entry latency |
| 4 | Monitor reads shared home flag at window start | — | Pending |
| 5 | Location authorization and prompts | Always required (D10). Prompt 1: "Allow While Using App" (provisional Always). Prompt 2 arrives later, when an event needs Always, usually with the app closed: "Keep Only While Using" / "Change to Always Allow". "Allow Once" blocks later Always requests. Precise required. | Pending |
| 6 | Apple's rules | Trial: D7. Location: D8. Screen Time: D9. Background location is allowed for its purpose (2.5.4, 5.1.5) with purpose strings that say what it is for. | — |

Radius: Apple says regions below 100–500 m are unreliable. `home.radiusMeters` stays 150 until device results; 200–300 m is the likely change.

**D54. Every night counts toward the free week; nights away or with Screen Time off are logged as what they were** (2026-11-20, #60). The founders' call: the trial isn't extended for nights that couldn't block, and the app doesn't game it either way. The app now records Screen Time access in the shared state (`screenTimeAllowed`, sent with `.permission` when what it reads changes), and every log line carries it (`Transition.screenTime`), the monitor's too once the app has seen the change. A line with Screen Time off doesn't count as Sleep running, whatever `active` says, since nothing was shielded. This week and the free week name such a night "off" (spoken "Screen Time off, nothing blocked"); it is one of the seven but not a blocked night and not a miss, so it's out of "N of M". The transition log shows "Screen Time off" on those lines. Numbered after D52–D53, which PR #59 (the sleep model) took.

**D55. The unlock economy, first pass** (2026-11-21, #61; founders, in chat). One pool of unlocks for every block, as before: a spend in a day block resets the refill run like a spend at night. Only nights Sleep actually ran count toward the refill, with Screen Time allowed: a night away, paused or with Screen Time off neither counts nor resets the run (amends D-6). The app records "Sleep ran since the last night end" (`UnlockSupply.sleepRan`), set after the night ends are counted so tonight can't credit last night; ends found together after the app slept through several credit at most the first. Unlocks carry over at purchase. The copy says "blocked nights" ("One returns after 4 more blocked nights without using any."). Still open in #61: the numbers (3, 7 nights, 5 minutes, 90 s), to be tuned with data science once the per-night record (#51) exists.

**D56. Without Always, a block tied to a place asks: run anywhere, or wait** (2026-11-21, #63; founders, in chat). Saving a block other than Sleep with a place while location isn't Always shows "Without Always location · Dusk can't tell when you're at Robarts Library. Study can run 9 am – 5 pm wherever you are, or wait until location is set to Always." with "Only at Robarts Library" and "Run anyway". The choice is `Block.onlyAtPlace`. Waiting, the block doesn't run; its rows say "Needs Always location" and "Waiting", and the editor says it waits. Once Always is granted it runs at its place either way. Sleep ignores the flag and keeps D37, so the paid core never depends on location (guideline 5.1.1).

**D57. One visual vocabulary** (2026-11-21, #72, from the wordless audit #70). One SF Symbol per concept and one concept per symbol, named in `TollSymbol` (design §2.6); every feature call site uses it. State has a glyph before its eyebrow on Home (`StateLine`) and beside its word on block rows (`StatusValue`); when nothing will block, a 64 pt glyph tile replaces "Not blocking". Unlocks show as dots under the blocked hero. "Open one app" is a button; "See all" and "New" carry a chevron and a plus; links to iOS Settings carry `arrow.up.forward.app` (`SettingsLink`). Notes carry a severity: Screen Time off is "broken" (warn triangle on `warnSoft`), While Using is "degraded" (`location.slash`). Permission states always carry a glyph. A new motion row: a pip empties or fills with a 200 ms crossfade. No new copy. The flow tickets (#74–#79) build on this.

**D58. The door reads without words** (2026-11-21, #75). The block screen's picture is the block's own symbol (a book for Study; the moon only for Sleep) over the unlocks as dots, drawn in one `UIGraphicsImageRenderer` pass from what `ShieldText` now carries (`kind`, `unlocksLeft`, `unlocksMax`); its title still says until when. Asking for the door draws the dot it would spend as a dashed ring. The wait has the `timer` glyph and a bar that fills over the 90 s; open has `lock.open` before its title and the same bar draining, with a tick where the regret time ends; the regret note uses `arrow.uturn.backward` (keep the unlock) and "Lock again" carries a lock. No unlocks left adds the refill as night ticks. No new copy.

**D59. The free week and the purchase read without words** (2026-11-21, #77). The free week is seven segments wherever it's shown: on Home's pill (the nights already ended filled, so night 2 and night 6 differ), at the top of the purchase sheet, and empty on Welcome's offer card. Buying or restoring no longer just closes the sheet: a done state appears with `checkmark.seal`, the founders' title "Every night is yours" (21 Nov, in chat), the seven segments full and "Done". Ask to Buy's pending sheet uses `person.badge.clock`. New scenario `purchase-done`.

**D60. The day strip fits any hours** (2026-11-21, founder's report). Home's strip drew a fixed 6 pm → 10 am, and returned nothing when the night didn't fit it: a Sleep block of 1:19 pm – 7:49 am, seen at 9:44 am, had no strip at all. The strip now shows the night that's on or the next one, on the boards' 6 pm → 10 am when that night fits and now is in it or the afternoon before; otherwise on a span fitted to the night and now (an hour either side, four equal whole-hour steps, at most a day). The hour labels come from the snapshot. The boards' night is unchanged.

**D61. "Open one app" is quiet** (2026-11-21, founder, in chat). The amber full-width button under the blocked hero drew more attention than the state. The door is the escape hatch: findable, not inviting. It is now a small grey capsule (`lock.open` + "Open one app", `surfaceRaised`, 32 pt, 44 pt hit area) beside the unlock dots, under the hero's line. It is still a button shape, so it passes the wordless test (design §5), but it no longer competes with the time. Amends D57's "Open one app is a button".

**D62. One record per night** (2026-11-21, #51). The app writes one line per ended Sleep night to `nights.jsonl` in the App Group, once per night, on foreground, so nights outlive the transition log's trimming. The line is the sleep model's contract 1 record exactly (`SleepModel.NightRecord`, `datascience/dusk_model/night.py`): planned and actual block times, home arrival, away all night, weekend, block-screen taps, unlocks used and returned; `policy` "fixed", offset 0, probability 1 while no model chooses the start; Health's sleep fields empty until #86. Dusk's own signals ride along under `dusk` (both readers ignore unknown keys): whether Sleep ran, "Never mind" taps and door asks apart, the last reach for a blocked app (the stand-in for sleep onset without Health, #87), paused, Screen Time off. Built from the log by `NightFacts` (TollCore, tested, and decoded as `SleepModel.NightRecord` in a test). The transition log screen can share the file, for replays. Nothing leaves the phone unless the user shares it.

**D63. Three tabs: Tonight, Your sleep, Blocks** (2026-11-21, founder, in chat). Separation of concerns, so Home doesn't overwhelm: **Tonight** is a glance (the pill, any card, the state, the unlocks and the door, the day strip; Settings stays its gear); **Your sleep** holds This week and the insights, and is where the sleep-improvement work lands (#88); **Blocks** holds every block, Sleep included, with New. The week card and the block list leave Home. Tab icons follow the symbol table (moon, chart.bar, rectangle.stack) with their names, so the bar passes the wordless test. One `DuskTabs` container drives the live app and the demo renders; scenarios name their tab and the screens pushed on it.

**D64. The tab screens use their room** (2026-11-21, founder, in chat). With the week and the blocks moved off Tonight (D63), its content sat at the top of an empty screen. Tonight is now a composition: what needs attention at the top (the bar, the free-night pill, a warning card), the state just above the middle (twice the room below as above), and the day strip at the bottom above the tab bar, like a horizon. At accessibility sizes the spacers collapse and the screen scrolls. Blocks keeps its limits pinned to the bottom, above the tab bar, with the spare room above them (the founder preferred it to moving them under the list).

**D65. Dusk is a sleep app; the lock is how it works** (2026-11-23, founder, in chat). Amends spec §1, §2, §7 and §8. Dusk sells better sleep, not app blocking. Sleep hours are the product; other blocks stay, quiet and low-friction (#89), and are no longer something setup or Home leads with.
- **The daily reason to open it is a fact about your own night.** Every morning: when the phone went down, sleep from Apple Health where there is any, and how that compares with you. One optional one-tap rating of how you slept. Once a week the card is a one-screen trend. Each touch takes under five seconds, and skipping one costs nothing: no streaks and nothing to keep up.
- **Feel good from true numbers.** Show headroom and progress against your own nights, never a shortfall. Potential comes from the person's own best nights ("you've done it before"), personal bests rather than streaks, and a bad night is neutral and forward-looking. No red and no "missed". This replaces spec §7's "no encouragement": the numbers stay facts, and a sentence may point at what they mean for you.
- **The model is behind the scenes.** The sleep model ships inside the app, so nothing about a night leaves the phone (D52). People never operate it. They see what it learned as a plain insight, and when it moves tonight's start, a short reason. Personal timing is offered once, in plain words, after the first week, needs Apple Health until the phone-only signal is validated (#87), and can be turned off at any time. Everyone else keeps the time they chose. The fixed ±30 minutes the start can move is too much: data science dampens it (smaller and rarer moves) before the app uses it.
- **Which insights, measured how.** Insights come from a ledger that says, for each one, why it matters (studies), how Dusk can measure it (Health, Dusk's own signals, Screen Time, a morning tap) and how reliably it can be measured and predicted. Only insights that are well measured and actionable ship. The ledger lives with the rest of the product research in the founders' private strategy repo.
- **Onboarding is not setup.** Onboarding is the shortest path to a first locked night. Everything else is setup, offered later, in context, when it becomes useful: home, what stays open, Health, personal timing and other blocks.
- **Understandable without words, then in plain words.** Every screen must still make sense with its text removed or in a language the user can't read (the wordless test, D57–D59). Where there are words, they say what is happening in terms anyone already uses. There are no Dusk-only terms or phrases that need learning ("door", "unlocks" as a currency, a block called "Sleep"). The user-facing name for the night's hours is chosen from the ledger's language research.
- **Calm.** Quiet colour, slow motion (design §2.5), few elements, and nothing urgent unless something is actually broken.
- **Strategy is private, the app is open.** The thesis, evidence and insights ledgers, product research and their tickets live in the founders' private strategy repo. This repo stays public so anyone can check that nothing leaves the phone.

**D66. Personal timing moves once a week and settles** (2026-11-23, founder, in chat; amends D52–D53, follows D65). For people who opt in, the model no longer picks −30, 0 or +30 minutes each night. Thompson sampling with the 0.10 floor picks a start for the week and holds it all week. When the insight shows, the start settles on the side it supports, and the insight is the reason the person sees. When the 90% range sits inside ±15 minutes, the start settles back at the person's own time. Once settled, about one week in 14 tries again. In the simulator (`datascience/reports/dampening.md`), the start changes 0.5 times a week instead of 2.7, the sleep benefit is about the same (5.6 against 5.9 min a night sooner where people differ, and better than v0 from week 5), false insights stay at 3.5%, and 52% of people with a real effect of 15 minutes or more get the insight by night 56 (v0: 58%). Smaller moves were rejected: at ±15 minutes nobody learns anything by night 56. The costs: about 5% of people with a real effect are settled back at their own time, and a held week is more exposed to weeks that differ (exams, travel), which the pilot checks; the fallback is holding for 3 nights. The model spec's learning mark becomes "half of people with an effect of 15 minutes or more get an insight by night 56". The policy goes into the reference model, a new artifact and the Swift package before the app uses personal timing.

**D67. The escape is a pause: the whole block, 10 minutes, 3 a week** (2026-11-23, founder, in chat; replaces the door's one-app unlock (spec §7 Door, D-1 to D-6) and the refill run (D55)). Dusk's distinctness is in how it's tuned for sleep (D65, D66), not in the escape, so the escape should be the simplest thing that holds. From the block screen or Tonight, "Pause" starts a 60-second wait, which costs nothing to cancel. Then every block's shield lifts for 10 minutes and comes back on its own. There are 3 pauses a week, shared by every block (D55's one pool). They come back to 3 at the start of Monday's night (nights are keyed noon to noon, so a Sunday night doesn't refill midway), and unused ones don't carry over. "Lock again" within the first 2 minutes returns the pause (D-4's regret rule, kept). No app picker, no "unlocks returning after N nights": it reads as a pause symbol, a countdown and three dots. Code keeps the spec's names (`Door`, `Unlock`); the user sees "Pause". It reuses the door's timer: a 15-minute DeviceActivity interval from the end of the wait, warning at 10 minutes (D31). Night records log pauses where they logged unlocks (D62), so the model knows a night had an open stretch. Trade-off, accepted: a pause opens everything, not one app. The cap and the wait limit it, and an escape that's too tight pushes people to switch Screen Time off, which ends every night's lock.

**D68. Onboarding is the shortest path to a first locked night; the night is called Night; Blocks stays, quieter; one heads-up before the night** (2026-11-23, founder, in chat; follows D65).
- **Onboarding:** the free-week offer → when you get up (the night shown as moon 10:30 pm – 7:00 am sun) → allow Screen Time → pick the apps → ready. No map and no location prompt. Until home is set, the night's block runs on its hours wherever the phone is, as it already does with While Using location (D37, D50), and Tonight says so plainly. "Only when I'm home" is offered after the first night, as a card on Tonight and in Settings, and leads to the map and the location prompts. This amends spec §7 Setup and B-1's "home AND inside the window" for people who haven't set home.
- **Naming:** the hours are "Night" ("Tonight", "Your nights"), shown as moon start – end sun wherever there's room. Never "sleep window", "bedtime" or "sleep hours" as the name. The block itself is no longer shown as "Sleep" to people; it's their night. `Block.sleep` and `SleepWindow` stay as code names.
- **Blocks:** the tab stays (D63) but is quieter. Onboarding and Tonight never mention other blocks, and adding one stays one tap away (#89).
- **Heads-up:** one local notification 20 minutes before each night ("Night starts in 20 min", *(config)*). Permission is asked after the first night, never in onboarding, and Settings can switch it off. No other notifications. This amends spec §2's "no notifications".

**D69. The morning card: last night's facts on Tonight and Your sleep** (2026-11-23, #103; follows D65, D68).
- **Tonight, from the end of the night until noon:** last night replaces the "starts at" hero.
  - The planned night is a moon → sun bar, filled where the block shielded. A pause (D67) or leaving home is a gap.
  - The times shown are when the block first came on and last went off.
  - "You put it down N times" counts "Never mind" taps while the night's block was on (D46), and shows only above zero.
  - The last seven nights are dots. A night that ran is filled. A night away, after the trial or with Screen Time off is a hollow dot with its glyph. A night that was due and didn't run is a plain hollow dot, never a dash or "missed". The dots replace This week's bars and dashes (D46); the counting rules stay (#44, D54).
  - A night that was due and didn't run shows no morning card: Tonight looks ahead.
- **Evening:** "8 h 30 m phone-free tonight" goes under tonight's start.
- **Your sleep:**
  - "N nights" counts every night the block ran, from the night log (D62) and the transition log together, so it never goes down.
  - This week runs Monday night to Sunday night, keyed noon to noon (D67's week).
  - "A new week" shows from the end of Sunday's night until Monday's night starts, with "N nights last week" over seven empty dots.
  - "N nights this week · Your most in a week" shows only when this week beats every earlier week.
  - The "since week 1" change and the duplicate "nights blocked since" figure are gone: one number per card, and a comparison only when it's better.
- **Symbols:** `sun.max` (the night's end), `iphone.slash` (the phone put down), `arrow.up.to.line` (a personal best).

**D70. The pause, as built** (2026-11-23, #99; details of D67).
- **The week:** weeks are keyed by Monday's night (noon to noon), so the pauses come back at noon on Monday and the app says "every Monday at noon". A supply saved before D67 starts the current week full. A clock set back to an earlier week refills nothing. A clock set forward only borrows next week's pauses.
- **Where it starts:** the block screen's second button reads "Pause in Dusk" and opens the app at the pause sheet (iOS can't start the wait from the block screen). Tonight has a quiet "Pause" capsule beside the dots (D61). With none left, the capsule is hidden.
- **What it lifts:** while a pause is open, the engine sends the shield off for every block at once; they lock again when it ends. The door no longer carries an app (`Door.app`, `ShieldPlan.doorApp` and the app picker are gone).
- **The countdown:** it keeps D58's bar. A ring would break design §2.5 ("never rings that fill").
- **Night records** keep their JSON keys (`unlocks_used`, `unlocks_returned`), so the data-science reader is unchanged; they now count pauses.
- **Open:** the trial-ended state is also called "Paused" (`pause.circle`), which clashes with the escape's "Pause" (D57: one concept per symbol). It gets renamed in the plain-language pass (D65).

**D71. Onboarding to a first night, as built** (2026-11-23, #102, #76; details of D68).
- **The steps:** Welcome → when you get up → Screen Time → the apps → Ready, with 3 counted steps.
  - **When you get up** draws the night as moon start – end sun on Tonight's strip, without a "now" marker. Turning the wheel slides the night along a fixed axis, with no motion (§2.5 has no row for it).
  - **Screen Time:** the answer is a badge on its tile: a tick, or the warning triangle.
  - **Ready:** a tick before its eyebrow, the night picture, "Anywhere" with a globe, the apps with their count, the 3 pauses as dots, and the free week as segments.
- **Until home is set:** onboarding saves the night's block with no place, so it runs on its hours wherever the phone is (D37's path). Tonight's line reads "Anywhere · starts in …". The location card shows only when a block has a place.
- **The home card:** from the first night that ends after setup, while home isn't set, nothing is blocking and the free week runs, Tonight's top status area offers one quiet card: "Only when I'm home?" with a house, "Set home ›" and "Not now".
  - Warnings take the slot first, so there is one card at a time (`TonightCard` in the snapshot).
  - "Not now" hides it for good (`dismissedCards`); Settings keeps "Only when I'm home".
  - Both open a sheet: the map → location (Always asked once) → Always or location-off.
  - Home is saved once, at the end, by `setHome`, which waits during a night (B-3). With location denied, the map offers Open Settings and Not now.
- **Existing users** with home set see no change.

**D72. The heads-up, as built** (2026-11-23, #104; details of D68).
- **What:** one local notification, "Night starts in 20 min" *(config)*, with the night's hours as its body. Banners only: no sound, no badge (D65). Nothing else is ever notified.
- **When:** for each of the coming 7 nights *(config)*, 20 minutes before the start, so each night still gets one while Dusk stays closed. The extensions can't schedule (they never import TollData), so the app schedules the week ahead. The rule is `HeadsUp` in TollCore.
  - It never sends one late.
  - A held edit (B-3) sets the hours of every night after the current one.
  - None before setup, while the night's block is off, while Screen Time is off, for a night after the free week unless bought (P-2, judged night by night), while the Settings switch is off, or while iOS hasn't allowed it.
- **Rescheduled:** after every change the app makes, on every launch and foreground, and when the app sees a change the monitor wrote.
- **Asking:** never in onboarding. From the morning after the first night, Tonight's card slot offers "A heads-up before your night?" with a bell and the time it would arrive, plus "Turn on" and "Not now".
  - Order: warnings, then home, then the heads-up, one card at a time.
  - It shows only while iOS hasn't been asked. "Not now" hides it for good.
- **Settings:** a "Heads-up" switch, on by default once allowed. After iOS has said no, the row reads "Off in iOS Settings" and opens them.
- **Symbol:** `bell`.
- **Open:**
  - A heads-up already scheduled still arrives if Screen Time is switched off or the purchase is refunded while Dusk stays closed. The next open clears it.
  - Personal timing (#98) must feed the moved start into `HeadsUp` when it lands.

**D73. Other blocks are secondary and low-friction, as built** (2026-11-23, #89 with #62 and #78; details of D68).
- **Blocks tab:**
  - The night leads as its own card: its state, moon start – end sun over Tonight's strip, and its apps and place. It is never a block called "Sleep"; its editor is "Your nights", with no name, kind or Delete.
  - Other blocks are compact rows with their kind's tile and their state as a glyph and a word. "New block" is the card's last row, one tap from the tab.
  - The limits stay pinned at the bottom (D64): apps and sites as a bar, time windows as segments.
- **Adding:**
  - "New block" shows the four kinds. Picking one opens Apple's apps picker at once.
  - The kind brings a name and default hours *(config)*: Study, Work and Other 9 am – 5 pm on weekdays (sharing one time window, D40), Gym 6 – 7 pm on weekdays.
  - The place is optional, last, and Anywhere until chosen. Save is the next tap after the apps.
- **Editing:**
  - Hours change in place on the editor, not in a sheet. A ninth window is refused there.
  - Blocks other than the night have a name (at most 24 characters, not blank) and a kind that can be changed. Name and hours follow a new kind only while they're still the old kind's defaults.
  - Editors hide the tab bar.
- **Tonight:**
  - The hero is only ever the night.
  - A day block that's on is one quiet line under it ("Study on until 5:00 pm", with a lock and its kind). While the night isn't on, that line carries the Pause capsule, since a pause lifts every block (D67).
  - The location card shows only when the night has a place and talks only about the night. A day block at a place shows "Anywhere" on Blocks and in its editor. This amends D71 and follows D68's "Tonight never mentions other blocks".
- **Wordless:** the kind's tile (the moon for the night) says which block; a lock against a clock says whether it's on; the bar and segments say how full the limits are; a dashed tile marks the row Save waits for.

**D74. Plain words on every screen** (2026-11-24; the pass D65 and D68 called for; every change, with its reason, is in `docs/copy-pass.md`).
- **The rule:** everyday words ("blocked", "open", "night", "pause") are fine. Dusk-only terms that need learning are not, and a test enforces it: `CopyTermsTests` fails on "door", "unlock", "sleep window", "sleep hours", "time window", "bedtime", "streak", "missed", "!", praise words and "most adults".
- **One word, one concept:** the free week ending is **Off**, with a power symbol, not "Paused". "Pause" is only the escape (D67, D70). "Block" is never used for a street size.
- **About the person:** "phone-free" and "you put it down", never "it stopped you". The week-against-week bars are gone because they compared whether or not it was better. The purchase sheet says "N nights phone-free", not "5 of 7".
- **The night:** "runs on its hours" is now "starts and ends at its set times". The night's block is stored as "Night", and the block screen says "This app is blocked for the night".
- **No norms:** "Most adults need 7 to 9 hours" is gone.
- **Welcome:** "Your nights, phone-free." replaces "Buy back your sleep.", an idiom that reads as paying for sleep and doesn't translate. The App Store subtitle is the founders' call (`docs/app-store.md`).
- **Limits:** "Time windows" are now "Sets of hours".


**D75. Tonight says what its times mean; the strip is the whole day** (2026-11-24, founder, in chat; with the UX audit's Tonight findings, #120; amends D33, D60, D69's evening line and D74's "phone-free").
- **Eyebrows say what the big time is:** "Apps lock at" (a later day is named: "Apps lock Monday at"), "Apps locked until", "Paused until" with "Then locked until 7:00 am", "Night ends at" with "Apps lock when you're home" while away, "Dusk is off", "Screen Time is off", "Your night". Never "Tonight" alone.
- **Quantities say what they count:** "8 h 30 m phone-free tonight" is gone. "N nights with apps locked" on the purchase sheet; "N nights locked" and "N h locked at night" on Your sleep, and the hours count only the night's block. "Never mind" taps are "You chose sleep" (founder).
- **Only what's tappable looks tappable:** the free-week pill opens the purchase sheet, with a chevron, a pressed state and a hint. There's no pill while away, while locked or with no night. Off's glyph has no tile.
- **The strip is the whole day,** wake to wake. The night is the tall amber bar with its moon; other blocks are shorter grey bars with their glyph. Solid while on, outlined before, faint once over, dashed when nothing will block. Every segment is a button of at least 44 pt (close ones share one); a tap opens a system popover with name, state, hours, apps, place and "Edit ›". Under the morning card the strip says "Tonight 10:30 pm". Setup and Blocks keep the night-only picture. The day starts at wake, so D76's gap will fit before the moon.
- **The pause stays on Tonight:** the pause sheet can be swiped away; the hero shows the paused state with "Lock again", and Pause reopens the sheet. The dots say "2 of 3 left this week".
- **No dead end:** "Nothing scheduled" offers "Set your night". At accessibility sizes the state comes before any card.

**D76. Apps lock before bed, and the gap grows with you** (2026-11-24, founder, in chat; amends spec §7 Setup, D66 and D68).
- **Terms:**
  - **Bed** is the night's start as set today (wake minus 8 h 30 m, editable).
  - **The lock** starts a gap before bed. Wake never moves.
  - On screen: "Apps lock at 10:15 pm · 15 min before bed". `CopyTermsTests` bans "bedtime" (D74), so it's "before bed".
- **The gap:** starts at 15 minutes and grows toward 60 *(config)*. The app never grows it past 60; a person may choose up to 90 by hand.
- **Weekly rule,** judged at Monday noon, with the pauses' week (D70) and personal timing's held week (D66):
  - **Smooth week** (the lock ran at least 4 nights, at most 1 pause started inside the gap, Screen Time never off): +15.
  - **Hard week** (2 or more pauses started inside the gap): −15.
  - **Screen Time switched off:** −15, and no growth for 2 weeks.
  - **Anything else:** hold.
  - After an ease, two smooth weeks in a row are needed to grow again. A pause used outside the gap never counts against anyone (D67). "Never mind" taps don't gate.
- **What people see:**
  - **Tonight:** shows the lock time and the gap.
  - **Monday:** a card says this week's gap and last week's ("Up from 15"), with one tap to keep the old one. An ease shows only the new number (D65).
  - **Settings › Before bed:** "Grows with you" (now and next), or a fixed gap from 0 to 90.
  - **The heads-up** (D72) comes 20 minutes before the lock.
- **With personal timing (D66):** the gap sets the plan. For people who opt in, personal timing still tries −30, 0 or +30 around it, held for a week.
  - If earlier helps, the gap keeps growing.
  - If the effect is small and the start settles, growth stops.
  - If later helps, the gap eases a step.
  - This stands only if the simulator shows D66's marks still hold. If not, personal timing waits until the gap settles.
- **Rollout:**
  - New installs start at 15 minutes.
  - People already using Dusk keep their night as it is (gap 0), and see one card: "Lock apps 15 min before bed?".
- **Data:** night records gain the gap and the bed time; `planned_bedtime` means bed. This is a contract change (D62), so both readers update.

**D77. The gap and personal timing share the start; learning counts people still using Dusk** (2026-11-24, founder, in chat; follows D76, #114).
- The simulator (`datascience/reports/gap.md`) found:
  - With the growing gap as the plan and personal timing testing around it, coverage, false insights and safety hold. The learning mark sits on its line: 50% of people with effects of 15 minutes or more get an insight by night 56, and 52.6% among people still using Screen Time.
  - D76's fallback, personal timing waiting for the gap to settle, is worse on every mark.
- **D76's plan stands.** The learning mark counts people still using Dusk, since leaving is the gap's cost and isn't a failure to learn.
- Coverage falls below 85% only when nearly everyone grows the gap to 60 smoothly; the pilot watches for that.
- **Follow-up:** run past 8 weeks, D66's policy alone shows false insights above 5% by week 12. Its own ticket.

**D78. The free trial is 14 nights, and its start follows the Apple ID** (2026-11-24, founder, in chat; amends D7, P-1, P-4).
- Fourteen nights free, then $9.99 once.
- The trial start stays in the Keychain, which survives deleting the app. It's also written as an iCloud Keychain item, so a new or erased phone on the same Apple ID continues the same trial; the earliest start wins.
- Nothing but the date, no Dusk server. If iCloud Keychain is off, it's unchanged.
- Built in #115.

**D79. Your sky, and landmarks** (2026-11-24, founder, in chat; amends spec §2 "share cards").
- On Your sleep, each night the lock ran lights one star, in a fixed order that completes real constellations (the Big Dipper first). Only lit stars and the lines between them are drawn. It only adds: away, off and unbought nights leave it as it was, and every night is one equal star.
- The newest star appears with a single 200 ms crossfade, a new design §2.5 row. Nothing twinkles or loops.
- Quiet landmark mornings at 7, 30, 100 and 365 nights.
- At a landmark, and only then, the sky and the number can be shared as an image made on the phone through the system share sheet. No data leaves except what the person sends.
- Delight, not a lever: no counts of what's left, no "next landmark" hint.

**D80. Before bed: three small helpers in the gap** (2026-11-24, founder, in chat; follows D76).
- During the gap before bed, and only then, Tonight has a quiet "Before bed" capsule, introduced once by a card in Tonight's slot (after warnings, home and the heads-up). It offers:
  - **write tomorrow's list, on paper:** one sheet, no typing field;
  - **breathe for 3 minutes with a soft tone, screen off:** made in the app, keeps playing when locked, then fades;
  - **a word game to play in bed with your eyes closed:** one text sheet.
- Each ends with "Put the phone down".
- Never notified, never counted, never a task, and nothing on the morning card or the sky. Settings can switch it off.
- A private flag in the night record notes that a helper was used. It's never shown to the person; it's there for the pilot (a D62 contract change).
- No meditation library and no sleep sounds.

**D81. Your sky, as built** (2026-11-24, #118; details of D79).
- **The count:** one star per night the lock ran, D69's count, now one rule (`NightsRan`) for Your sleep and the morning card. The card reads "N nights locked" (founder).
- **The stars:**
  - 150 from the Yale Bright Star Catalogue (5th revised edition, public domain), embedded as Swift data, so nothing is fetched.
  - 23 simplified stick figures. Each keeps its real shape; sizes are evened out so small figures read, and their places relative to each other are arranged, not real.
  - Lighting order: Big Dipper (7), Cassiopeia, Little Dipper, Orion (30) … Pegasus (100) … Draco (150).
- **Past 150:** nights light the stars again, each pass a little brighter, so every night still adds.
- **The card:** a dark sky in both appearances, running to the card's edges above the moon and number. It frames the lit stars and widens as it fills.
- **The newest star:** accent, from the morning until the next night starts. It crossfades in 200 ms once, the first time Your sleep shows it (design §2.5).
- **Landmarks** at 7, 30, 100 and 365 *(config)*. The morning card shows the completed shape, "30 nights. Orion is in your sky." and share. The shared image (`ImageRenderer`, `ShareLink`) is the sky, the moon and "N nights locked", and nothing else.
- **VoiceOver:** "Your sky. 23 nights locked. 3 constellations."

**D82. The 14 free nights, as built** (2026-11-24, #115; details of D78).
- **Two rows of seven:** the free nights are drawn as segments, one row per week, on Welcome, Ready, the pill and the purchase sheet. Tonight's segment is an accent outline, so the drawing matches "Night 5 of 14" without words, and the purchase sheet's segments tell VoiceOver the same. After the trial, Your sleep shows the frozen free nights as two rows of seven dots.
- **"Free nights", not "free week":** "14 nights free", "Start my free nights", "Free nights used", "Your free nights ended …", "Your free nights", Settings' "Free nights". The trial counts nights, and a night that skips days takes longer than two weeks. Code names (`FreeWeek`) are unchanged for now.
- **The trial start is kept twice:** in the phone's Keychain and as an iCloud Keychain item (`kSecAttrSynchronizable`, after first unlock). At setup, launch and foreground the earliest wins and is copied to whichever is missing or later, so a phone that started before this change gets its iCloud copy, and a new phone that finished setup before the copy arrived takes the earlier date. With iCloud Keychain off, nothing changes. The privacy label stays "Data Not Collected".
- The free nights are looked for `7 × (nights + 1)` days ahead, so a night that runs once a week still reaches its 14th.

**D83. The gap before bed, as built** (2026-11-24, #113; details of D76 and D77).
- **The hours:** the night stores bed → wake. Every rule about when it's on, the DeviceActivity schedule and the heads-up use bed minus the gap; a lock before midnight starts on the day before. Blocks and the night picture keep bed. Personal timing (#98) moves bed; the lock stays bed minus the gap.
- **The week:** judged at the first reconcile on or after Monday noon (the pauses' week, D70), with `datascience/sim/gap_rule.py`'s rule. Facts are kept as they happen: nights the lock ran, pauses asked for before bed, Screen Time seen off. Weeks nothing woke through hold; at most 8 are judged.
- **Changes:** from Settings › Before bed, Monday's "Keep" or the offer, a change applies at once unless the night is on; then it applies when the night ends (B-3). A fixed gap is never judged.
- **Installs:** new ones start at 15, growing. Existing ones start at 0, fixed, with one Tonight card: "Lock apps 15 min before bed?".
- **Records:** `planned_bedtime` is bed; `bed` and `gap_min` are added. Older records read as gap 0.
- **Words and pictures:** the hero adds "15 min before bed" under "Apps lock at"; the heads-up is "Apps lock in 20 min"; Ready's title is "Apps lock at 10:15 pm tonight."; Monday's card is "This week, apps lock 30 min before bed · Up from 15" with "Keep 15". The strip draws the gap as a lower step before the moon, at least 8 pt wide, so it reads without colour. The glyph is `moon.haze`.
- **Open (#127):** if Dusk isn't opened between Monday noon and Monday's lock, that night's schedule and heads-up still use last week's gap.

**D84. The audit outside Tonight** (2026-11-24, #121; findings in `docs/ux-audit-2026-11.md`).
- **Your sleep counts every night:** 7 days, 30 days and All time read the night records (D62) merged with the transition log's nights not yet recorded, a record winning. Night records gain `dusk.locked_min` (the night's block shielding, pauses left out) and `dusk.taps` (each "Never mind"); the model's readers ignore them, so the D62 contract holds. Older records fall back to block end − block start. The chart spans the night's own hours and has a spoken summary; it is hidden when a range has no taps.
- **One home picker:** the map, reached from Tonight, Settings and the night editor's Place row. Once home is set it offers "Use anywhere" (`Command.useAnywhere`), held during the night like any edit (B-3); Settings' row shows the held change as "On/Off from 7:00 am".
- **Sheets pin their actions** under scrolling content at every size (design §2.1): the pause sheet's "Lock again", the purchase sheet's "Keep it". After the 2-minute window the pause sheet says "This pause is used. Locking ends it early."
- **The block screen** offers "Open Dusk to pause", titles every block "Blocked until …", says "This site" for a website, and with none left reads "No pauses left. They come back Monday."
- **Settings:** "Last night · Mon 10:30 pm – 7:00 am" is the night's own; restore says "Purchase restored."; the Blocks row is gone (Blocks is a tab); links that leave the app have the leave glyph; a version line sits at the bottom.
- **One sentence for the pause everywhere:** "A pause opens blocked apps for 10 minutes."
- **The purchase sheet** hides stats at 0 and drops "pauses used".

**D85. Before bed's helpers, as built** (2026-11-24, #119; details of D80).
- **Where:** a grey "Before bed" capsule (`moon.haze`) under the pauses on Tonight, only while the night is locked and not paused, before bed, with the helpers on. One card introduces it: "Something for the next N minutes?", where N is the minutes left until bed, with "Show me" and "Not now". Answering the card or opening the capsule puts it away. In the gap it comes after any warning; other offers never show while apps are locked.
- **Settings:** no second row. Settings › Before bed's sheet holds the helpers' switch (on by default) and the tone's length (3 min, 1–10) under the gap. They apply at once; B-3 doesn't apply to them.
- **The sheet:** "Pick one. Each ends with the phone down." Write tomorrow's list (pencil), Breathe for 3 minutes (`wind`), Try this in bed (`eye.half.closed`). Each page has "Done" and "Something else". Pages swap without motion and keep one height.
- **The tone:** a sine made on the phone with AVAudioEngine, 196 to 262 Hz, 4.5 s up and 5.5 s down, in over 3 s and fading over the last 15 s. It plays like a timer: through the silent switch and with the screen locked (the background audio mode, `ios/Config/App-Info.plist`; review note in `docs/app-store.md`), pausing other audio until it ends. A call, an alarm or headphones coming out end it. No visual pacer.
- **Records:** `helper` names the last helper opened that night ("list", "breathe", "words") or is null; older records read as none. Nothing shows or counts it.

**D86. Tonight's cards float; a card never moves the state** (2026-11-24, founder feedback).
- **The layout** (below accessibility sizes): Tonight is laid out as if there were no card. The bar is at the top. The state sits a little above centre, with a third of the free room above it and two thirds below. The strip is at the bottom.
- **The pill:** the free-night pill sits centred in the bar, beside the gear. It drops its segments before it would crowd the gear, so it appearing or ending moves nothing.
- **The card:** a card or note (Screen Time off, location, Tonight's card) shows one at a time, in that order. It goes where it fits without touching the state, its pauses, the Before bed capsule or the strip:
  1. 20 pt above the strip;
  2. else 4 pt under the bar;
  3. else 20 pt under the state block. The strip then moves down and the screen scrolls, while the state stays put.
- **Not a popup:** no scrim, dimming, blur or extra shadow, and nothing is modal. A card arrives and leaves with a 200 ms fade in place (design §2.5).
- **At accessibility sizes nothing changes:** one scrolling column with the state, then the pill and card, then the strip.
- **VoiceOver** reads the bar, the state, the card, then the strip.
- **Replaces** D48's "the card 12 pt under the pill" below accessibility sizes. D48 still holds at accessibility sizes.
- **Not changed:** the block editor's note for a running block still pushes the editor down when it appears (#133).

**D87. Steady screens: a state change never moves what's above or beside it** (2026-11-25, founder feedback, #133). D86's rule for Tonight holds on every screen. It was checked by comparing frames in `ui.json` for each pair of states.
- **The block editor:** the note for a block that's on ("Study is on until 5:00 pm.") sits at the top of the pinned bar, above Delete and Save. When a block comes on mid-edit, the bar grows upward while the card, Delete and Save stay put. The note fades 200 ms in place (design §2.5, "A card or note arrives or leaves").
- **Sheets keep one height through a flow.** The pause sheet's choosing, waiting and open states share the tallest height (470); "none left" keeps 390. The purchase sheet's outcomes reached from the offer keep the offer's 674, so a short outcome sits in a tall, quiet sheet. "Nothing to restore", opened from Settings, keeps 374.
- **A button keeps its line when a quiet link comes or goes.** The pause sheet keeps the link's room, empty, under Cancel and Lock again. On Before bed's breathe page, the tone's line under Stop is the height of a link.
- **A passing line goes below what stays:** the map's "Finding where you are" sits under the privacy line.
- **Welcome scrolls at accessibility sizes,** with its button pinned (design §2.1).
- **Not changed** (#135): after buying, the outcome's button sits on the standard line, 46 pt below "Keep it"; the map's button lifts 28 pt when location is denied and "Not now" appears. Standard list rows expanding in Settings, and the system sheet's own motion, are out of scope.

**D88. Your sky, seen through** (2026-11-25, founder, in chat; details of D79 and D81; replaces D81's "The card" and "The newest star").
- **Full bleed:** Your sleep opens onto the sky, edge to edge under the status bar, filling 45% of the screen at every text size. "Your sleep" and last night's moon sit on it; "N nights locked" sits on the land just under it. The land is a fixed, abstract hill in the page's `bg`, with a fainter ridge behind. The sky is the same night in both appearances; only the land follows light or dark. Its bar is see-through over the sky and takes the page's colour once the sky has scrolled away.
- **Light:** one of three fixed palettes, chosen by the phone's hour when the screen opens: evening from 4 pm, night from 9 pm, morning from 5 am (`TollConfig.sky`). Evening has a low amber glow behind the hills, night almost none, morning a cool blue-grey. Nothing moves between them. The colours are `SkyColor` tokens (design).
- **Atmosphere:** a fixed, seeded dust and a soft Milky Way. They are not catalogue stars; unlit stars are still never drawn, so the sky never shows what's left.
- **True details:**
  - Stars are sized by magnitude and tinted subtly (38%) by their real B–V colour, from BSC5, added for all 150.
  - Last night's moon phase comes from the mean synodic month, worked out on the phone, and is lit on the correct side for the night's place (north by default).
  - A completed figure's name sits in small capitals beside it, and is left off where it would cover another name or a star (#137 for contrast).
- **Every star is a night:** a tap within 22 pt of a lit star opens a system popover with that night's date and "Locked 10:15 pm – 7:00 am"; past 150 stars, it shows the latest night for that star. VoiceOver keeps the sky as one element and names the completed constellations: "Your sky. 30 nights locked. 4 constellations: the Big Dipper, Cassiopeia, the Little Dipper, Orion."
- **Empty sky:** dust, Milky Way, moon and land, with "Your first star comes with your first locked night."
- **The newest star** brightens over 450 ms, then its lines draw from the star they join over 450 ms, once. With Reduce Motion it is a 200 ms crossfade (design §2.5).
- **One renderer** (`SkyScene`) draws:
  - Your sleep;
  - the landmark tile;
  - the 1080 × 1920 share poster: evening sky over dark land, moon, named figures, "N nights locked", the date and a small wordmark. It is still shared only on landmarks.

**D89. Your sky's names, faint until asked** (2026-11-25, founder, in chat; #137 item 1; details of D88).
- **Faint by default.** Names and figure lines stay faint (`line`, the dark `label3`), so the sky reads as a sky. Faint names are decorative chart labels and are the one exception to the 4.5:1 text rule. VoiceOver says every name, and a tap shows them legibly.
- **A tap on the open sky** (not within 22 pt of a lit star) brightens every name to `nameBright` and every line to `lineBright`; another tap fades them. The change is a 200 ms crossfade (design §2.5).
  - `nameBright` is the dark `label`, at least 4.5:1 in every light. The worst measured is 5.2:1 at a placed name, and 4.5:1 just above the land in the morning.
  - `lineBright` is the dark `label2`.
- **Tapping a star:** while that star's night is open, its figure's lines and name brighten the same way and the rest stay as they are. An incomplete figure has no name, so only its lit lines brighten. A line belongs to the figure that draws it.
- **Nothing is kept.** The sky is faint again whenever Your sleep disappears or the app goes to the background. No timer, pulse or glow dims anything on its own.
- **The empty sky** has nothing to brighten, so a tap does nothing.
- **VoiceOver:** the sky stays one element. Its hint is "Double-tap to show the names." ("Double-tap to fade the names." once they're shown); double-tap does what a tap on the open sky does.
- **Names never sit on the land.**
- **The rule** is `SkyFocus` in TollCore, tested.

**D90. Every flow is charted in `docs/flows/`** (2026-11-25, founder, in chat).
- **One Mermaid chart per flow, as built.** Each screen names its render scenario, each state check appears in the code's order, and iOS's own UI is drawn apart, so a UX audit can pair a chart with its renders.
- **`docs/flows/data.md`** lists every store Dusk keeps on the phone, with its format, version, writers and readers, and what a format change does to it.
- **A PR that changes a flow updates its chart.** The README's table says which source folders each chart covers. There is no CI check.
- **Found while charting:**
  - An unreadable state file resets the person to Welcome, and the next wake overwrites it (`data.md`, risk 1). This and the other storage risks are fixed in #140, before any new stored field or enum case.
  - Flow doubts are in #141.

**D91. Last night's card is for review, not the hero** (2026-11-25, founder, in chat; amends D69, D75 and D86).
- **Tonight's hero shows the coming night all day** ("Apps lock at …"), so Tonight keeps one look.
- **When last night is kept:** from its end until the next lock starts, when the night ran, was away, or had Screen Time off.
- **Each morning until noon,** last night floats as Tonight's card in D86's band:
  - It comes after the Screen Time and location notes and before the offers.
  - It shows even while another block is on.
  - A quiet "OK" puts it away for that night only.
- **All day,** last night sits at the strip's start as a faint amber stub with its moon. A tap opens the same card in the strip's popover, a sheet at accessibility sizes.
- **The card says what each part is:**
  - "Last night";
  - "Apps locked from 10:15 pm to 7:00 am", over a moon → sun bar;
  - "Apps open from … to …" where the bar breaks;
  - "You chose sleep over a locked app N times";
  - "Last 7 nights" (or "Your first 7 nights") over the dots, which are the seven nights up to last night;
  - on landmark mornings, the landmark and Share inside it.
- **Removed:** D75's "Tonight 10:30 pm" over the strip (the hero says it), and D69's "replaces the starts-at hero".

**D92. Data on the phone changes safely** (2026-11-25, #140, after D90; reviewed independently before merge). Dusk never loses a person to a format.
- **Reading is lossy.** A missing key takes its default, an unknown enum value takes its safe fallback, and an element that can't be read is dropped alone.
- **A bad file is never written over:**
  - A file that can't be opened (before first unlock) is never written, and nothing runs.
  - One that can't be parsed is kept aside (`state.unreadable-*`). The night comes back from the latest night record, and Tonight shows one note, "Dusk couldn't read its settings and kept your night. Choose your apps again.", until the apps are chosen.
  - One read in part, or at another schema, is kept before the first write over it.
- **`state.json` carries `schema`, `minReader` and `writtenBy`:**
  - The schema is raised on every change of shape or meaning.
  - A file without `minReader` is read as schema 2, whatever its label, because builds before this one rewrote files without changing the label.
  - A build below `minReader` applies no command, follows the file for the shield, logs nothing, and Tonight says "This version of Dusk can't save changes. Update it in TestFlight."
  - Migrations are steps on the JSON as written. Each has a fixture made by its own build's encoder, kept forever. Changes expand, then contract.
- **The night log is append-only,** with `record` and `rev`:
  - A correction is a new line, and every reader takes the highest `rev`.
  - `model_version` is the artifact this build carries (`BundledModel.version`).
  - Nights are recorded before the log is trimmed: by the monitor at each sweep, and by the app on opening. A night that can't be written keeps the log untrimmed.
- **`model.json` is a cache,** rebuilt from the night log whenever the artifact changes. Swift and Python share a rebuild fixture.
- **The Keychain trial start's format is frozen:**
  - Only "not found" means there's no start; any other answer is unknown, and nothing is written that pass.
  - An unreadable value counts as a start no later than when it was written, and is never written over.
- **One-time flows** exist only for what a person must decide. They live in a registry in TollCore, show at a calm moment and at most one a day, and take safe defaults after the third "Not now". None are registered yet.
- **Trade-off, accepted:** a build below a file's `minReader` can't save edits or pauses until it's updated. That only happens on TestFlight.

**D93. Last night folds to one row each morning** (2026-11-25, founder, in chat; amends D91).
- **Folded by default.** Each morning until noon, last night sits in D86's band as one quiet row on the card surface: one line of body text, with 12 pt above and below. The row holds:
  - the moon and "Last night";
  - the night's outcome as a glyph and words:
    - `lock` "Locked 8 h 45 m": the minutes apps were locked, leaving out breaks;
    - `figure.walk` "Away, nothing locked";
    - `hourglass` "Screen Time was off";
    - on a landmark morning, the landmark's line in place of the length;
  - `chevron.down`.
- **One button.** The whole row opens the full D91 card, which grows up from the row with its bottom edge kept 20 pt above the strip. The open header ("Last night", "OK", `chevron.up`) folds it again.
- **When the open card doesn't fit** above the strip, it sits under the state and the screen scrolls. It never goes under the bar, and the state never moves.
- **Never kept.** It is folded each time Tonight appears and when the app goes to the background.
- **"OK" is only in the open card.** The folded row is quiet enough to stay until noon.
- **The strip's popover** still opens the full card.
- **VoiceOver:**
  - One button: "Last night, apps locked 8 hours 45 minutes", plus the landmark's line on a landmark morning.
  - Its value is "Collapsed" or "Expanded".
  - Its hint is "Double-tap to show last night.".
- **Motion** (design §2.5): it grows over 300 ms and its content fades in after the first 100 ms. With Reduce Motion, a 200 ms crossfade.
- **The rule** is `Morning.status` and `statusSpoken` in TollCore, tested.

**D94. Tonight's band is one designed system** (2026-11-25, founder feedback; amends D86, D91 and D93).
- **Kinds, each with its time:**
  - **Problems** show at any time until fixed. They are: Screen Time off, a build that can't save, a night without its apps, and location short of Always.
  - **Night cards:** Before bed's card shows only in the gap. Monday's card shows from Monday noon until Tuesday noon, while nothing is locked.
  - **A one-time flow, then setup offers** (home, then the heads-up, then the gap offer). These show only at calm times:
    - nothing is locked;
    - free nights are left, or Dusk is bought;
    - it is not during the night, and not within `band.nightMinutes` (60) of the lock.

    Offers also need a night to have ended since setup.
  - **Last night's row** shows from wake until noon, until OK, and never in the hour before the lock.
- **One card, by kind:** a problem first, then a night card, then a flow, then a setup offer. Last night's folded row may sit under the card, nearest the strip. There are never more than two items.
- **The hour before the lock belongs to the night.**
  - Before the gap: at most Monday's card.
  - In the gap: Before bed's card, or nothing.
  - Offers and flows wait for tomorrow.
- **Opening:** last night opens upward. While it is open, a card above it fades out in place over 200 ms, and comes back when it folds. Nothing is pushed into the state or covered.
- **The chevrons follow the motion:** the folded row shows `chevron.up` and the open header `chevron.down`.
- **Amends D91:** last night's row no longer waits behind the location, lost-apps or can't-save notes; it sits under them. With Screen Time off, last night still isn't shown.
- **Amends D86:** "one at a time" becomes one card plus last night's row.
- **The heads-up offer is a setup offer.** It asks once, and in the last hour it would describe tomorrow's heads-up.
- **The rule** is `TonightBand` in TollCore, tested. It is charted in `docs/flows/tonight.md`.

**D95. Easy on the eyes, text still strong** (2026-11-25, founder feedback; eye-comfort audit, with research in the founders' private ledger).
- **Dark stays the default (D36).** If someone chooses Light or Match iPhone, that choice stands; the app never forces dark over Light.
- **Light mode is warm paper.** The page is `#EDEAE4` and cards are `#E6E3DC`, both near 80% luminance, and nothing is pure white.
  - Cards are never brighter than the page. A step of tone and a one-pixel `separator` hairline (`tollSurface`) set them apart.
  - Sheets use the card colour.
  - Near-white fell from 39–89% of light screens to 0–3%; what's left is Apple's glass tab bar.
- **Dark mode is a warm near-black** (`#131210`), with the same contrast as before.
- **Text stays strong.** Body text is 13:1 or more on every surface, and never under 7:1. Secondary text is 5.4:1 or more, in both appearances. Increase Contrast goes further.
- **`label3` is for marks, never words.** Disabled titles, footnotes and headers use `label2`. The sky's faint names (D89) are the exception.
- **No large white areas:**
  - Apple's segmented control takes `chosen` instead of white.
  - The launch screen is the dark page.
  - The app asks for the reading white point (`UIWhitePointAdaptivityStyleReading`).
  - The shield and the system accent follow the palette.
- **The warm palette is a choice of look,** with no claim about sleep.

**D96. Motion is critically damped springs, scoped to what changes** (2026-11-25, founder: "smooth, premium-grade" motion).
- **Curves.** Every animation is a no-bounce spring (`.smooth`) at design §2.5's durations (200, 300, 450 ms). It starts at once and never overshoots, and a tap mid-way retargets it instead of restarting it.
- **Scoping.** Each animation is scoped with `value:` (or `animation(_:body:)`) to the view whose value changes. Tonight's state never animates with the band (D86).
- **Last night's card is one surface** whose height animates, with its content clipped to it. The header rides the top edge. What differs between the row and the open card only fades: in after the first 100 ms, out at once. Nothing lands before its container and nothing reflows. A card above it fades in place and never moves.
- **Amends D93/D94:** the chevron is one glyph turned half a turn on the card's curve, not a swap from `chevron.up` to `chevron.down`. With Reduce Motion it crossfades.
- **Sheet pages** (the door's states, Before bed, Purchase's outcome) swap in place inside a container that stays: the old out at once, the new in after 100 ms, 300 ms in all (`Motion.pageSwap`). A `Group` hands its transition to each new page, and that page can't animate its own arrival, so pages popped.
- **Renders can film an interaction** (`motion` lines, `motion.mp4`, `ios/scripts/motion-strip.sh`; `docs/renders.md`). The simulator shows continuity, not frame rate, haptics or a tap mid-animation; those are device rows 177–186.
- **Left open:** Setup's progress bar slides with each push (for the onboarding rewrite, #144); the pause bar steps once a second; below AX sizes, an open card that doesn't fit above the strip moves the band under the state (row 179).

**D97. Onboarding fitted to the person's sleep, as built** (2026-11-25, #144, founder; amends D68, D71, D76 and D83; follows D92).
- **The night is three parts.** The night's block stores the person's sleep, bed (falling asleep) to wake. The lock is the buffer before sleep, sleep, and the buffer after waking: it starts at bed minus the buffer before and ends at wake plus the buffer after. Every rule about when the night is on, the DeviceActivity schedule, the heads-up and the night records use the lock; the night picture, the strip's snippet and Health compare with sleep.
- **Two buffers, one rule.** Before sleep is D76's gap; after waking is new. Each has a start, a target and a mode (grows or fixed); a start of 0 is none. D76's weekly rule judges both sides at Monday noon, +15 a smooth week, −15 a hard one, never past that side's target. A pause counts against the buffer it was asked in; one asked while asleep counts against nobody. When both sides changed the same Monday, the card names both in one line; "Keep last week's" puts back every side that grew.
- **Defaults (founder):** before sleep starts at 30 and grows to 60 for everyone; a person may start lower, and choose up to 90 by hand. After waking is on, starts at 15 and grows to 30, and can be set to 0; its words claim no more than a calmer start to the morning.
- **No per-person buffer targets at onboarding.** Health can't give the time to fall asleep (no reliable in-bed → asleep), and how much nights vary needs about six weeks. "Recommended to start" means the baseline; the sleep times are fitted, the buffers aren't. #145 personalises them later from Dusk's own nights.
- **Onboarding** (amends D68 and D71): Welcome ("Start my 14 free nights", then quieter "Buy it now · $9.99", then Restore; bought or cancelled, setup goes on) → Fit Dusk to your sleep (Use Apple Health / Set my hours myself) → Your sleep (found or asked, the same screen) → The time around your sleep → Screen Time → the apps → Ready. Five counted steps. Health is asked for where it's used, reversing D68's "Health later".
- **Health** reads `sleepAnalysis` only, never writes, keeps nothing off the phone. One source per night (a watch first, else the one with the most sleep). Usual times are the circular median of the last 28 days, with at least 7 nights, rounded to 5 minutes. Fri and Sat nights are set apart only with 3 or more of them and when either median differs by 45 minutes or more. A refusal reads as no nights; so does an iPhone without a watch (iOS 18 writes no sleep alone), so most people without a watch are asked, and the screen says plainly that Health had too few nights.
- **Data** (D92): schema 4, minReader 4: `gap.target`, `after`, `health`. Step 3 → 4 keeps every person's night as it was (sleep is their stored hours, before is their gap with D76's 60 as its target, after is none) and marks one-time flow #1 as owed. Night records are format 3: `after_min`; `bed`/`planned_bedtime` and `planned_wake` are planned sleep; Health's sleep arrives a day later as a `rev` correction, for people who chose Health.
- **One-time flow #1, "Fit Dusk to your sleep"** (`fit-sleep`, version 1): for people set up before this build. Tonight's band's one-time flow kind (D94), at calm times only; once shown it stays offered all that day until answered or "Not now", and never shows in the band's hour before the lock; its sheet runs onboarding's steps 2–4 from their own night, with the same defaults, keeping their gap if it's already 30 or more. "Not now" keeps their night; the third leaves it so for good.
- **Settings › Sleep** replaces Settings › Before bed: the hours, each buffer growing (tonight, grows to) or fixed, and the helpers. Save applies them in one change; hours and minutes wait for the night's end (B-3), targets and helpers apply at once.
- **Words and pictures:** "before bed" reads "before sleep" (Tonight's line, Monday's card, the offer, the helpers' capsule and sheet). The strip, last night's card, Ready, Settings and Your sleep draw before, sleep and after as three parts by height and place, never colour alone. New glyphs: `sun.haze` (after waking), `lock.open` (apps open again), `heart.text.square` (Apple Health).
- **Trade-off, accepted:** a TestFlight build from before this one can't save over a schema 4 file (D92's read-only), so a downgrade keeps the night but freezes edits until updated.
- **Setup's progress** sits in one fixed bar over each flow's navigation stack (onboarding, flow #1's sheet, set-home), so pages slide under it; a pushed step fills once the push has landed (D96, design §2.5's "Setup step push").
- **Open:** HealthKit must be enabled on the App ID before this merges, or Xcode Cloud can't sign the release (#86).

**D98. Nothing asks for a permission before its screen** (2026-11-27, founder's TestFlight report: "the app instantly asked for permissions rather than waiting for the specific scene"). Every launch opened the place watch, with a `CLServiceSession` asking for Always and the `CLMonitor` (D10), before any screen. On a fresh install iOS takes that session as a request, so the location prompt appeared over Welcome. The watch now opens only once Dusk has Always, at launch or the moment it is given, and the monitor is synced only while it is open. Below Always, region events can't reach a closed app and blocks run on their hours (D37), so nothing is lost. Screen Time, notifications and Health were already asked only from their own screens. Device row 202.

**D99. Model v1: personal timing holds a week, and the zero test holds for as long as Dusk is used** (2026-11-27, #98, #117; details of D66).
- **The week.** `sleep-model.v1` (schema 2) holds a start Monday to Sunday by night date, drawn by Thompson sampling with the 0.10 floor. Each week it settles on the insight's side, or at the plan once the 90% range is inside ±15; settled people explore in 7% of weeks. Settling is checked afresh each week, and only at week boundaries. A held start that stops being allowed is redrawn that night.
- **Logging.** Every night of a hold logs the chance of its draw, plus `policy` "held", `hold_start` and `settled`; the latest record gives the hold back after a rebuild (D92).
- **False insights stay under 5% for a year.** Past 30 usable nights, a new insight needs a zero test whose miss chance shrinks as 0.02·(30/n)²; an insight already showing keeps the 98% test. Null people shown a false insight within a year: 3.8% (3.1–5.0% over six runs), against 9.8% with the fixed test. The D66 learning mark stays at 52%. The cost is later insights for real effects (43% against 62% of "differ" people within a year).
- **Not fixed:** when a person's usual time wanders or drifts, false insights reach about 12% in a year, because the model treats each night's noise as independent. The model's intercept needs to wander too (#154).
- **Not on the phone yet.** SleepModel's API gains `Hold`, `chooseStart` and `PersonState.shown` (source-compatible), but the app doesn't choose starts with it, and records still say "fixed" (#155). Old `model.json` caches rebuild because the artifact changed.
- **Assumed, for the founders:** spending starts at 30 usable nights (40 keeps slightly more learning, 53.8% against 52.2%, but lets 4.5–5.9% false insights through in a year).

**D100. Monday's change applies with Dusk closed** (2026-11-27, #127; closes D83's open point).
- **A noon wake.** The monitor wakes every day from 12:01 to 12:16 (`t.1201-1216`, `WeekTurn`). Every saved reconcile asks for it while either buffer grows (D97), and stops it when both are fixed. Its start and end both reconcile, so the end is a second chance after a restart before the first unlock.
- **On Monday** the wake judges the week (D76, D97), so the DeviceActivity schedule moves to the new lock that afternoon: earlier after a growth, later after an ease. When a buffer changed and iOS allows notifications, the monitor replaces that night's heads-ups (`HeadsUpNotifications` in TollScreenTime, UserNotifications only, waiting at most 2 s for iOS). Other days' wakes change nothing but log `weekTurn`.
- **Chosen over scheduling both outcomes ahead:** one activity (18 of the 20 at most), nothing to withdraw, and the same judgement every reconcile already runs. Daily rather than weekly, because a repeating hour-and-minute schedule is the form already checked on device.
- **Trade-off, accepted:** `weekTurn` is a new transition cause, so a build from before it drops those noon lines, which almost never carry a night's change.
- **Settings › How it works** says the rule, and every number in it comes from `TollConfig` (#52).
- **Assumed, for the founders:** the App Store subtitle is "Your nights, phone-free", matching Welcome (the alternative is "Buy back your sleep"). The review notes' Apple guideline numbers are to be checked before submitting.
- **Amends D98:** a demo launch never opens the place watch; its simulated Always opened the real one, and iOS prompted over the renders.

**D101. Buffer targets fitted from the person's own weeks** (2026-11-27, #145, #61; follows D76, D97).
- **The rule** (`BufferSuggestion`, TollCore, with a Python reference and 323 parity cases in `datascience/economy/`). Each side reads its last 12 weeks from the night records, judged as Monday judges them (Screen Time off counts as hard). With fewer than 4 judged weeks the target is the baseline (60 before sleep, 30 after waking), so onboarding always offers the baseline. Otherwise the target is one step below the lowest level the person found hard at least as often as smooth (above their comfortable level), never below that level and never above the baseline.
- **Past 60, only on Health's sign.** Before sleep can go one step past the person's level only after 3 smooth weeks there with no pause in the buffer, and when Health shows sleep starting 20 minutes or more after planned sleep (median of 14 or more lock nights). Bounds: 30–90 before, 15–30 after. Personal timing must not try −30 while the buffer is above 60 (#155).
- **Where it shows.** Only one-time flow #1 offers it, with "Fitted to your nights so far." Monday's growth rule and Settings › Sleep are unchanged.
- **Records.** Night records gain `dusk.pauses_before`, `dusk.pauses_after`, `dusk.waits` and `dusk.waits_cancelled`, without a format raise; older records don't count.
- **In the simulator** (`datascience/reports/buffers.md`), every D66 mark matches D97's baseline. Dropout falls from 17.1% to 16.1% at 8 weeks and from 22.1% to 19.7% at 12. The D66 learning mark is 47.1%, below 50% because of D97's start of 30 (49.8% with a start of 15), not the fit.
- **#61, the pause numbers: no change until real records exist** (`datascience/reports/pauses.md`). Pause length barely matters, and a cap of one a night is worse. Whether more pauses would help depends on whether more on offer creates more wants, which is unmeasured. About 75 people for 12 weeks pins the share of weeks that run out to ±5 points. Telling whether running out leads to Screen Time going off needs a randomised 3-against-4 test.
- **Assumed, for the founders:** fitted targets only through the flow (refitting every Monday is safe in the simulator); the raise past 60 is kept, gated on Health; the buffer after waking never exceeds 30.

**D102. Polish after D84–D101** (2026-11-27, #124, #129, #135, #137, #141, #151, #66).
- **Steady bars (#135, amends D87's "Not changed").** `LinkRoom` moves to TollUI and is the rule wherever a bottom bar can gain or lose a quiet link: the room stays, empty. Purchase's terms leave the bar for the scrolling content, so Keep it, Done, OK and Try again share one line, with one 14 pt overhang on every page. The home map always ends with a link's room. Welcome keeps "Buy it now"'s room once bought.
- **Pause bar (#151).** It steps with its countdown once a second and has no motion of its own; a continuous fill would move the whole time the sheet is open (§2.5's "Never"). The same with Reduce Motion. "Keep it" has no spinner, because a spinner loops.
- **Segments are the free nights only (#129).** "No pauses left" draws the pauses' week as night dots, Monday's first, nights to come dashed (the sheet grows from 390 to 430 pt). Blocks' sets of hours is a `CapacityBar`.
- **Words (#129).**
  - Choosing a pause says "This uses 1 of 2 left this week".
  - The regret line names a time ("Lock again before 11:43 pm and you keep the pause").
  - Ready says "3 pauses a week, 10 min each" and "…or Dusk stops locking".
  - Purchase's done page adds "Dusk keeps locking your apps every night."
  - `usedLabel` is removed.
- **Tonight (#124, #129).** A break in last night's bar that was a pause carries the `pause` glyph; a time away carries none. A held "Only when I'm home" change is said on the hero ("You're home · Anywhere from the next night").
- **Ready (#66):** on a fresh start, tonight's free segment is ringed.
- **Buffers (#141):** saving an unchanged buffer during the night holds nothing, and choosing the one in force takes a held change back.
- **Your sky (#137):** the landmark tile carries last night's moon, clear of the shape; the poster's wordmark goes through `tollType`, so wordless draws it as a bar.
- **Intended, recorded in the charts (#141).** Screen Time off's note stays after the free nights. Offers and the pill wait while any block is on. "Open Settings" on Choose Always saves home at once. Ask to Buy approvals and refunds reach the extensions at the next app run (only the app asks StoreKit, spec §9). `door-none` answers a stale ask.
- **Assumed, for the founders:**
  - Purchase's terms move into the content (rather than an empty band under Done).
  - The landmark tile carries the moon.
  - "No pauses left" draws the week (rather than dropping it).
- **Left:** #160, #161, #162.

**D103. Blocks, round two** (2026-11-27, #78, #110, #129, #141; details of D73).
- **A block's line is facts, each led by its glyph** (`FactLine`): house, pin or globe for where; an hourglass while waiting for Always; the clock for hours, with the days riding on it; the grid for apps; the calendar when weekends differ. VoiceOver's text is unchanged.
- **Held changes (B-3).** A held change is amber with its clock ("Changes apply at 5:00 pm"); a held delete is `warn` with the trash.
- **App icons.** The editor's Apps row shows up to three of the apps' own icons. New ones arrive as from the picker (D73's motion); those already there don't move.
- **Folding.** Past `blocks.foldAbove` (3) other blocks, they fold into one row: "N other blocks" with the kinds' glyphs, or the one on now with its lock. It opens on a tap, and by itself while one is on; a tap isn't kept. The chevron turns half a turn (§2.5).
- **Lengths.** The hours show their length; the night's says its sleep and the minutes locked before and after it.
- **Full sets of hours.** New block says what frees one ("Give two blocks the same hours to free one").
- **Demos** use the fixture's app counts with stand-in tiles.
- **Assumed, for the founders:** the fold threshold of 3, and no apps-count fact on other blocks' rows.

**D104. Your sleep leads with the person's improvement** (2026-11-27, #85, #86, #87, #88; founder: "sleep is the hero").
- **The measures** (`SleepTrends`, TollCore): Asleep by, Time asleep, How steady (of falling asleep), and Reaching for your phone (every tap on a locked app after the lock).
- **Without Health's sleep** on at least 3 of the last 7 nights, Dusk's own stand-ins show instead, named as what they are: Phone down by (the last reach for a locked app), Nights locked, How steady (of the last reach), and Reaching. Under them: "From Dusk's own nights, not measured sleep. A watch adds real sleep times." The stand-in is unvalidated, so it is never called sleep.
- **The trend rule.** The first 7 nights with a value are compared with the last 7; at least 5 recent nights are needed, all after the first 7. A change is said only past a floor (15 min; 0.5 reaches a night; 2 nights locked) and 2.2 Welch standard errors of the person's own nights. How steady is the average distance from the middle night, first 14 against last 14 (at least 10 recent), floor 10 min. A measure shows from 3 values (7 for How steady); before that nothing is said. In simulation, with no real change and heavy-tailed nights, it claims a change about 4% of the time (1–3% for How steady) and catches a real 30-minute shift about 45% of the time. The thresholds are to be validated against real exports (#165).
- **Words and shapes.** Facts against the person's own first nights, both ways (founder, 27 Nov: "state it as a fact"): "25 min earlier than your first 7 nights", "40 min later than your first 7 nights". The glyphs are up-right (with `ok`), down-right and equal, never colour alone. Each chart shows 14 nights, the first level dashed and the last week solid.
- **Layout** (founder: "under the sky"). "Night by night" sits under the sky (D88) and before the week.
- **Last night's card** leads with Health's sleep when the night's record has the correction ("Asleep 11:20 pm – 6:55 am · 7 h 35 m"; folded, "Asleep 7 h 35 m"), and with the lock otherwise.
- **The ask (#86).** For someone who skipped Health, the open card offers "See how you slept" once, the morning after the first night that ran. It's worked out from the nights, with nothing stored. Your sleep keeps "Add your sleep from Apple Health" while Health isn't chosen. Health counts as chosen whatever iOS answers, since a refusal reads as no nights.
- **Not shown yet:** the sleep model's insight beside the measures, which waits for personal timing (#155).
- **Assumed, for the founders:** without Health, Time asleep becomes Nights locked; the first nights are the first 7 since setup, not Health's history from before Dusk.

**D105. The most important thing on a screen is the first thing seen** (2026-11-28, founder: "what are the most important things on a given screen, are those things highlighted, or is something else dragging the attention away"). A design principle (design.md §1, principle 9) and a check every screen change runs before review (§1.1).
- **Where it came from.** The wordless pass (#70) put Tonight's state glyph on its own above the eyebrow. It made the states tell apart without words, but the founder felt something was off. The glyph floated detached, it added a tier so the eye landed on the icon before the time, and it pushed the time down.
- **The rule it settled for state glyphs:** with a time on screen, the glyph stays small and inline beside the eyebrow (as since D75), growing with Dynamic Type. Without a time (off, Screen Time off, no blocks), the glyph stands alone and large in the time's place. This covers evening, locked, away and the pause open.
- **What it asks of reviews:** name the screen's one or two most important things, check the render shows them first, and demote whatever pulls the eye away, even something useful.

**D106. Every screen passes the wordless test** (2026-11-28, #70, #74, #76, #79, #124; the founder picked per screen, which set D105's glyph rule).
- **Tonight.** With a time on screen, main's small glyph stays before the eyebrow and the big time keeps its place (founder; checked equal y on every timed state). With no time, the glyph stands alone and large: the 64 pt mark replaces the time when nothing will block (off, Screen Time off), and a 26 pt moon sits over "Your night" when there is none. The read-only note gets its own glyph (`exclamationmark.arrow.triangle.2.circlepath`) and the recovered note the apps grid, instead of borrowing location.slash.
- **Onboarding.** Welcome draws a moon with a lock above its words (dropped on phones too small for it). Times found in Health carry Health's glyph. Ready's tick is a mark over its eyebrow and its pauses are dots. Set home with location denied says so in a degraded note.
- **Settings.** "Is everything working?" leads each row with the tile of what it checks; "Turn on" carries the leaves-the-app glyph.
- **Dynamic Type.** Glyphs beside words grow with the text (`tollGlyph`); a large mark grows up to 2× (1.5× at 64 pt). Glyphs inside fixed geometry (the strip, night dots) and the gear keep their size. The hero's line wraps.
- **No copy changed.**
- **Left:** Settings' App and Help cards are still words only; the around sheet's minutes read only as digits; Ready's pinned bar covers much of its content at AX5 (#168).

**D107. Personal timing on the phone, built and off until offered** (2026-11-28, #155; details of D66, D99, D101).
- **Off for everyone until the offer exists** (D65: offered once after the first week, needs Health, can be turned off; #171). `timing` in `state.json` holds the switch, the start in force by night, and the generator.
- **The week's start.** For a person with timing and Health on, the app draws the start with `SleepModel.chooseStart` on opening. It draws for the next night that hasn't started, 90 minutes or more before its lock, with the person's model brought up to date by last night and Health's correction. Every process locks with it. It is put in force or let go only between nights (B-3).
- **Within the buffers.** The start moves only the lock, from bed minus the buffer before sleep. It never starts after bed, never more than 90 minutes before sleep, and never earlier while the buffer before sleep is above 60 (D101). Wake and the buffer after waking never move.
- **A week holds one start,** Monday to Sunday by the night's date. It is let go when Sunday's night ends, with the noon wake (D100) as a second chance. A buffer change the start no longer fits, or switching timing off, gives the next night back to the person's own time. A week the app isn't opened in runs at the person's own time and is recorded "fixed".
- **Records** (no format raise): every night of a hold writes `policy` "held", `hold_start`, `settled`, and the hold's offset and chance, whether or not the lock ran. `gap_min` stays the buffer's setting; the lock started at bed − `gap_min` + `action_offset_min`. The buffer suggestion (D101) reads a held night's buffer as `gap_min − action_offset_min`.
- **Data** (D92): schema 5 adds `timing`, and step 4 → 5 writes it off. minReader is 5 only while timing holds anything, so a downgrade still saves for everyone else. A lost state file brings back timing, Health and the start from the latest held record.
- **The app only.** The monitor would need the model and a person's state brought up to date from the whole night log, against its size budget. `TollConfig.timing.offsets` must equal the artifact's actions; a test checks it, so a new artifact with other actions allows no new start until the config follows.

**D108. Your sleep's change lines are judged weekly, robustly, and spent over time** (2026-11-28, #165; amends D104's trend rule).
- **Why.** Re-judged every day, D104's rule told about half of people with no real change of an "earlier" or "later" at some point within 12 weeks. That was measured on simulated heavy-tailed nights and on a real Health export (n=1, private). Real nights are noisier and wander more than the simulator assumed (#154).
- **Weekly.** The line is judged on the week that ended before the latest Monday noon (D99 and D100's week), and held until the next. Values and charts still move nightly. Nothing is stored. A week with fewer than 5 nights shows no line until the next Monday.
- **Robust.** 20% trimmed means. The person's noise is pooled within weeks, winsorized, over every judged week, so one wild night can't make or hide a change.
- **Spent over time.** The k-th look needs a miss chance of 0.02/k² (Student's t, Yuen's degrees of freedom), plus D104's floors. A change said the week before, the same way, is kept at the first look's test.
- **Result.**
  - With no change in level, 2.9–4.3% of people are ever told of one within 26 weeks across the public stress profiles (`datascience/reports/trends.md`).
  - Replayed on the private export, in shuffled order: at most about 5% within 12 weeks, against D104's 46%.
  - A line changes about once or twice in 12 weeks.
  - Power for a real 30-minute shift is 5–66% by 12 weeks, depending on the noise.
- **The baseline stays the first nights,** because the line names them (D104). A level that wanders is described truly, not counted as false.
- **Reference:** `datascience/trends/`, with 417 parity fixtures.
- **Left:** #173 (How steady after an early shift, a change in noise alone, Health's late correction) and #174 (the last-reach stand-in, which needs Dusk's own nights beside Health).

**D109. Apple's screen time after bed, in its own row** (2026-11-28, #65; amends D5, follows D46 and D104; the founder confirmed `com.advan.toll.Report` has Family Controls (Distribution) and App Groups).
- **A fifth target (amends D5).** `Report/` (`TollReport`, `com.advan.toll.Report`) is a DeviceActivityReport extension. It is the one more `project.pbxproj` edit the pivot needed. It imports only TollCore and never TollData, and adds no DeviceActivity monitored activity.
- **What it shows:** last night, bed to wake. That is the night's stored hours without the buffers, starting at setup for a night set up part-way (`AfterBed.lastNight`). It counts this iPhone only, every segment added up.
- **The number is Apple's.** iOS draws it inside Dusk, and Dusk can't read it, so it is never compared with Dusk's numbers, stored, or used in a rule. It fills the place D46 held for Apple's tile, as its own row rather than a third column.
- **Where it sits.** At the foot of last night's open card, after the last 7 nights. On Your sleep, after "Night by night" and before the week. Only with Screen Time on and a night that has ended.
- **How it looks.** A raised tile with 12 pt corners (Apple's look), Screen Time's hourglass growing with the text, "Screen time after bed" and "Last night, from Screen Time", with the number at the end (or under the words at accessibility sizes). Body weight for the words and the number, so it never outshouts the card's headline or the measures (D105).
- **Assumed, for the founders:** last night only, not the week; the row hides without Screen Time rather than offering to turn it on.

**D110. The heads-up's answer, a switch for other blocks, and the last wordless rows** (2026-11-28, #160, #161, #162, #168).
- **The heads-up's answer (#160).** After the offer's "Turn on", Tonight's band shows the answer once, in the setup slot (D94): "Heads-up on" with tonight's time and OK, or, if refused in iOS's prompt, "Notifications are off for Dusk" with Open Settings. It is held in memory until OK or the app goes to the background, and comes before a flow or the next offer. It is `TonightBand`'s rule, tested.
- **A switch for other blocks (#161; founder: "yes, but not during the block").**
  - Other blocks have an on/off switch in their editor, applied on Save.
  - Off is refused inside the block's hours (`CommandError.cannotSwitchOff`), even away from its place, so leaving, switching off and coming back is never a way out. The switch is dimmed then, with "Can be turned off after 5:00 pm".
  - Turned on inside its hours, the hours it's in count as ended (B-4), so it first locks at its next start.
  - The night has no switch.
  - On Blocks, an off row has a dashed tile, a grey title, and the power glyph with "Off".
  - The rule is `BlockSwitch`, tested.
  - The editor over the Blocks row, by the attention check (D105): a column of switches would outshout the night's card.
- **The activity log (#162)** uses the page and `tollSurface` cards (D95), no white.
- **Wordless (#168).** Every Settings row leads with its tile, and the free nights show their segments. The buffer sheets' minutes are striped bars at the night picture's scale. Ready's footnote scrolls at accessibility sizes, with only Done pinned.
- **Assumed, for the founders:** off is refused inside the hours even when the block isn't locking (away, after the free nights, Screen Time off); the heads-up's answer shows once.
- **Left:** the open landmark card under the tab bar (#162, narrowed).

**D111. Last night's open card keeps to its room** (2026-11-28, #162; amends D93 and D96; details of D86 and D87).
- **Capped, not moved.** Below accessibility sizes, the open card is never taller than the room between the state and the strip (20 pt from each). Past that, its header stays with "OK" and the fold, and the details scroll inside the card. The band and the strip stay where the folded row had them, so nothing runs under the tab bar and the state never moves (D86). Only when even the folded band can't fit there does it go under the state, as before.
- **The cut edge fades** over 28 pt while more is below. The fade has no motion.
- **One surface (D96):** the details keep one frame in both states, so opening changes only the card's height. Each opening starts at the top.
- **A landmark follows the night.** In last night's details the landmark comes after the sentence and bar, before the taps and the week, on Tonight's card and in the strip's popover alike (D105).
- **Chosen over** dropping the week's dots on landmark mornings, or folding "Screen time after bed" to one line. On iPhone 17 the open landmark card needs about 400 pt against about 250 of room, so neither fits alone; the cap fits every phone and size.
- **At accessibility sizes,** "OK" leaves the open card's header, where it crowded "Last night" and the chevron, and ends the card.
- **The block editor at accessibility sizes** pins only Save. Delete block and the note for a block that's on end the scrolling page, the note last, so its coming moves nothing (D87).
- **Renders** gain an `xxxl` variant and a `device` choice (`docs/renders.md`).
- **Assumed, for the founders:** the landmark's move up; OK at the card's end at accessibility sizes; the cut edge's fade.
- **Resolves** D96's "Left open" about the band moving under the state (device row 179).
- **Left:** the smallest phone at xxxL with a card above, where the folded band already can't fit and the open card still runs under the tab bar until the page scrolls; and the block editor's pinned note, Delete and Save at xxxL on the smallest phone (about 28% of the screen); both in #178.

**D112. Personal timing is offered once, after the first week** (2026-11-28, #171; details of D65 and D107).
- **The offer.** One-time flow #2, `personal-timing`, comes after #1 in the registry. It applies to a person who is set up, chose Apple Health, and hasn't turned timing on. It is ready once 7 nights have ended since setup (`timing.offerAfterNights`), however each went. It shows at calm times only, like D94's flows. Flows gain a `ready` predicate beside `applies`.
- **The card and the sheet.** Each line says what it does, what it never does (the wake-up never moves; never more than 90 min before sleep, never after falling asleep), and where it's turned off. Turn on, or Keep my own time, answers it for good. Cancel leaves it offered. The third "Not now" leaves timing off.
- **Tonight's reason.** While this week's start isn't the person's own, the line under the time reads "30 min earlier this week, to learn what helps". It takes the "N min before sleep" line's place, in label2 with `arrow.left.and.right`, so the time keeps its place (D105). It shows only before the lock.
- **Settings › Sleep.** "Learn what helps your sleep" is a switch applied with Save. Its line says what it does, or this week's start once on. Without Health, the row says so and offers Health, which turns the switch on (still to be saved). Turning timing on draws this week's start straight away. Turning it off gives the next night back to the person's own time (D107), so it never ends a lock that's on.
- **The rules** are `Flows.timing`, `HeldStart` and `TimingSetting`, tested in `TimingOfferTests`.
- **Assumed, for the founders:**
  - "The first week" is 7 nights ended since setup, not 7 nights with Health's sleep.
  - Keep my own time answers the offer for good.
  - A settled week (D66) gives the same "to learn what helps" reason until the insight is on screen.
  - In a held week Tonight drops "N min before sleep" for the reason; the strip still draws the buffer.
  - The row sits last in Settings › Sleep.

**D113. Sleep model v2: a ranged noise scale, Student-t zero tests and a learning mark of 40%** (2026-11-28, #154, #165; amends D66 and D99; the founders accepted v2 and its cost).
- **Why.** v1's ranges assumed a person's usual time holds still. Under realistic weekly wander it showed false insights to up to 86% of people within a year (#154).
- **v2** (`sleep-model.v2`, artifact schema 3):
  - The noise scale is estimated from weekly sums (Newey–West, κ²), from 5 nights.
  - The zero tests use Student t, with a base of 94.5%.
  - No insight before 28 usable nights (was 14).
  - `intercept_week_sd` is built in and set to 0.
- **Result.** Within a year, false insights stay between 1.9% and 4.6% across the plain null, wander, drift and nine invented profiles (`sim/profiles.py`), against 9–96% for v1. Wrong-sign insights fall under 1%.
- **The cost.** Fewer people with a real effect see an insight. D66's learning mark (an effect of 15 min or more shows an insight by night 56) is lowered from half to 40% for v2, the founders' call. The pass criteria measure 41.7% and CI enforces it; six other runs give 38.4–43.1%, so the mark sits inside v2's spread. The spec's night-28 check stays waived.
- **The invented profiles** bracket how much people's usual time moves: level sd {20, 45, 90} min, weekly memory {0.2, 0.6, 0.97}, and heavy-tail shares {0, 15%, 40%}. Their range was checked against a real Health export (n=1, private). By the founders' choice none sits within 10% of it. The trends study's grid (D108) follows the same idea, and its rule and fixtures are unchanged.
- **Assumed, for the founders:** no insight before 28 usable nights.
- **Left:** re-measuring how much usual times move on the pilot's nights (#183).

**D114. Your sleep's change lines: How steady against the days around each night; a noisier first week keeps its own error; Health's late night accepted** (2026-11-28, #173; amends D108).
- **How steady** reads each night's distance from the middle of the nights within three days of it, in the same window (`TollConfig.trends.steadyAround` = 3).
  - A usual time that moved in the first 14 nights, or that moves week to week, is Asleep by's to say. D108 counted that move a second time, as "steadier".
  - On invented profiles, a 60-minute shift at night 8 told 42% of people with 20-minute nights "steadier" under D108; now 2.6%. Every shift and wander case is 1.7–3.5%.
  - The cost: plain nulls are 2.1–3.7% (from 1.2–2.5%), and power to catch a real halving of the noise by week 12 is 6–12% (from 8–14%).
  - The value reads about a tenth smaller (± 18 instead of ± 20 for 30-minute nights). The copy is unchanged and still true.
- **A first week noisier than the weeks since.** Past 1.5× the weeks' pooled spread (`firstNoiseRatio`), each side takes its own noise (Yuen's test, Welch's degrees of freedom).
  - With half the noise from week 3, false level changes fall from 3.3–6.1% to 1.4–4.6%.
  - The cost: 3–5 points of power for real shifts, and up to 2.6 on heavy-tailed profiles.
- **Health's late night is accepted.** When Sunday's sleep arrives after Monday noon, the line can change once, toward the fuller week.
  - With no real change, it flips between "about the same" and a change on 0.1–0.3% of judged weeks; up to 5.9% when a real change sits at the test's edge.
  - Freezing the line at noon would need a stored judgement or a correction time (D92), and would hide a night Dusk already has for a week.
- **Result.** Every null of the study stays at 1.2–4.6% by week 26 across the public profiles (`datascience/reports/trends.md`). Parity is exact on 420 fixtures.
- **Assumed, for the founders:** How steady's new middle, with values about 10% smaller; the 1.5× guard; accepting the late change.
- **Left, needing real nights (#183, #159):**
  - how often Health's Sunday sleep arrives after Monday noon;
  - how often a real first week passes the 1.5× guard;
  - how the ±3-day middle behaves on weekday/weekend patterns.

**D115. The smallest phone at large text: opening never moves anything, and the editor pins only Save** (2026-11-28, #178, #181; details of D86, D87, D93 and D111).
- **Last night under the state keeps the folded band's room.** On the iPhone SE with a card above, at the default size and at xxxL, even the folded band (a card and last night's row) can't fit between the state and the strip, so it goes under the state, as before (D86's last place).
  - Opened, it is never taller than the folded band: it grows over the card's room while the card fades (D94), and its details scroll inside (D111). Opening moves nothing: not the state, the band or the strip.
  - Before, the open card on the SE at the default size pushed the strip off the screen (y 733); now it stays at 532.
- **The strip can still sit partly under the tab bar there.** On the SE the bar, the state, the folded band and the strip are taller than the screen, so the strip sits where the folded band puts it and the page scrolls to it. This was so when folded; opening no longer makes it worse. Chosen over folding the card above or shrinking the state by text size.
- **The editor's bar on the smallest phone.** At xxxL on a phone under 700 pt tall (the SE), the block editor pins only Save, as at accessibility sizes (D111). Delete block and the note for a block that's on end the page, the note last.
  - On the SE at xxxL the bar went from 30% of the screen to 12%. Taller phones keep note, Delete and Save at xxxL (25% on iPhone 17).
  - The rule reads the window's height, not the room the keyboard leaves, so typing never moves a button (`PinnedBar`).
- **Words stay whole at accessibility sizes.** Settings › Sleep's "Breathing tone" − / + and a block's on/off switch go under their words, as `CardRow` does for switches. Each control keeps its words as its label, so VoiceOver reads one row. Timing's "Use Apple Health" wraps flush left, its glyph on the first line.
- **Attention (D105).** Tonight on the SE: the state is seen first and stays put; the open card sits under it, the faded card leaves no outline. The editor on the SE at xxxL: the block's details and Save fill the screen; the red Delete and the note move to the page's end.
- **Assumed, for the founders:** xxxL is the line (the SE's bar is about 29% at every size below it, kept because the note explains why Save says "for after …"); the line is 700 pt (the SE is 667, the next phone 812); the strip stays partly under the tab bar in this one state.
- **Left:** Settings › Sleep at AX5 on the SE, where its pinned Save and the tab bar take about 30% of the screen (a different bar, not this issue). An open card with no card above in the same fallback would show only its header; no current phone or size reaches it.

**D116. The founders confirm what D111 to D115 assumed** (2026-11-28; confirms D111, D112, D113, D114 and D115).
- **D111:** the landmark moves up, OK goes to the card's end at accessibility sizes, and the cut edge fades.
- **D112:** "the first week" is 7 nights ended since setup; Keep my own time answers the offer for good; a settled week keeps the "to learn what helps" reason until the insight is on screen (#182); a held week's Tonight gives the reason in place of "N min before sleep".
- **D113:** no insight before 28 usable nights.
- **D114:** How steady's new middle, with values about 10% smaller; the 1.5× guard; accepting Health's late night.
- **D115:** xxxL is the line on phones under 700 pt; the strip stays partly under the tab bar in that one state.

**D117. Settings › Sleep hides the tab bar, as every editor does** (2026-11-28, #186; details of D73 and D115).
- **What.** Settings › Sleep is an editor: Save applies, Back leaves things as they were. Like the block editor (D73), it hides the tab bar, and Save is pinned in its place at every size and on every phone. Its bar already held only Save, so `PinnedBar`'s rule (D115) changes nothing here.
- **Result.** On the iPhone SE at AX5 the bottom went from 28% of the screen (Save and the tab bar) to 15%, and the first screen shows the whole hours. At the default size: 24% → 12% on the SE, 17% → 11% on iPhone 17.
- **Chosen over** ending the page with Save at accessibility sizes on short phones. Save would sit several screens below the hours, past the buffers, the helpers and timing, and Back would drop an edit that wasn't saved. Every other editor keeps its main button pinned.
- **Typing never moves a button:** the page has no text field, and hiding the tab bar is fixed for the screen.
- **Attention (D105).** The night picture and the hours come first; Save is the one pinned action, with no tab bar under it. Still open: at AX5 on the SE the title and its line take most of the first screen.
- **Assumed, for the founders:** no tabs while Settings › Sleep is open, as in the block editor; Back to Settings brings them back.

**D118. The sleep model's insight on Your sleep, and a settled week's reason on Tonight** (2026-11-28, #189, #182; details of D66, D104, D105 and D112; follows D113).
- **What shows.** When the model shows its insight, Your sleep leads with it under the sky, before the measures, headed "What Dusk found":
  - "Asleep N min sooner" or "Asleep N min later", with personal timing's glyph and the up-right or down-right glyph, as Asleep by marks its ways (never colour alone);
  - "You fell asleep sooner (later) because apps locked 30 min earlier.";
  - "Likely A to B min, from N nights": the model's 90% range, smaller end first. It never crosses zero, since the zero test that lets it show is stricter; an end that rounds to 0 shows as 1.
  - It is the only sentence in the app that says "because", since only the start was randomized. A test scans every Copy literal for it.
  - Never before 28 usable nights (D113).
- **Still learning.** With personal timing on and no insight, a quiet footnote with the timing glyph sits under the measures: "Dusk is still learning what helps your sleep, from N nights so far. Anything it finds shows here." It promises nothing, since the model may find nothing. With timing off nothing is said, but an insight from earlier weeks still shows.
- **Tonight.** A week whose start settled on the insight reads "30 min earlier (later) this week, from what Dusk found". That needs the hold to be `settled`, its offset on the insight's side, and the insight still showing. The line names where the insight is, not its minutes, so it never reads as a promise for tonight, and it fits `HeldStart`'s 46 characters. Every other held week keeps "to learn what helps": a week drawn to learn (even if the insight appears mid-week), a settled person's week of trying the other side, and a settled week whose insight stops holding.
- **An insight that stops holding** (`PersonState.shown` falls away) leaves without a word: the learning footnote takes its place, and Tonight's line goes back to "to learn what helps".
- **Layers.** TollData's `ModelStore.reading` reads `model.json` at launch, before the first frame, and after each refresh. A cache built by another artifact reads as nothing until it is rebuilt. It hands TollCore a plain `ModelReading`, kept in memory only; nothing new is stored and the schema is unchanged. TollFeatures and the extensions never import SleepModel.
- **Attention (D105).** Your sleep: the sky first, then the insight, the one result Dusk earns, set at the measures' size so it doesn't outshout the sky; still learning is a footnote, not a result. Tonight: the time leads, and the reason stays in its quiet line.
- **Assumed, for the founders:**
  - Tonight points to the insight rather than restating its minutes.
  - The later case is told as the model's fact about earlier starts, while that person's settled week locks later.
  - The insight leads Your sleep, above the measures.
  - The learning footnote shows whenever timing is on and nothing is found, including for people settled back at their own time.
  - An insight still shows after timing is switched off.
  - The range is the model's 90% range, worded "Likely".
- **Left:** a render on the smallest phone; `HomeSnapshot.swift` and `DemoScenario.swift`, already over the 300-line guide, grew a little.

**D119. Dusk's website** (2026-11-29, founder: a static site on Cloudflare Pages, "based on other enterprise apps' pages").
- **What.** `site/` is a static site: home, privacy and support, with a 404 page. Plain HTML and CSS with no script, cookies, web fonts or anything from another origin; `site/_headers` sets a CSP that refuses them. A site for an app whose promise is that nothing leaves the phone doesn't track its visitors either.
- **Words and screens.** The words follow `docs/app-store.md` and the app's copy, with no sleep or research claims. Screenshots are real renders, dark and light. The insight's screen is left out: sample numbers beside "because" would read as a promise.
- **Privacy.** The privacy page is `docs/privacy.md` word for word, and changes with it. `docs/privacy.md` was brought up to D118: the night log, screen time after bed, personal timing and its insight, and sharing the sky.
- **Deploy.** Cloudflare Pages builds nothing: output `site`, branch `main` (`docs/site.md`). Once the domain works, `TOLL_PRIVACY_URL` and `TOLL_SUPPORT_EMAIL` are set, and App Store Connect's URLs point at /privacy/ and /support/.
- **Assumed, for the founders:** the site links the public repo ("Read the app's code"); the hero's button goes to "How it works" until there is an App Store link.

**D120. The website moves to its own private repo** (2026-11-30, founder: keep the site's deploy out of the public repo's hot path; amends D119).
- **What.** `site/` leaves this repo for a private one, which Cloudflare Pages deploys. Cloudflare's GitHub app is given that repo only, so nothing in the deploy reaches this public repo, and a change here can't publish the site.
- **No link to the code.** The site no longer links this repo ("Read the app's code", "Source code"). This repo stays public, so anyone can still check that nothing leaves the phone; the site just doesn't point at it.
- **What stays here.** `docs/privacy.md` is still the privacy page's source, and `docs/app-store.md` and the app's copy are still the site's words (`docs/site.md`).

**D121. Seven free nights again, and no price written in the app** (2026-11-30, founder, in chat; amends D78 and D82, returns to P-1's and D7's seven nights; changes D34's fallback and D112's timing).
- **Seven nights.** `trial.nights` is 7. Welcome ("7 nights free", "Start my 7 free nights"), the pill ("Night 5 of 7 free"), Settings, the purchase sheet and Your sleep all read it from the config. D82's segments are one row of seven. D78's start in the Keychain and iCloud Keychain is unchanged.
- **The price is StoreKit's only, so it can change in App Store Connect with no app update.** The app holds no price. Until StoreKit answers, each line reads without a number: "Then one purchase.", "Buy it now", "One purchase, for good", "…until the purchase.", Settings' "Keep it", and the sheet's "One purchase" on the price's own line, so nothing moves when the price arrives. The app asks again at each foreground while the price is unknown. `CopyTermsTests` fails on a currency amount in `Copy`. The store listing's words name no price; the website's do and are changed by hand with it.
- **The morning the free nights end comes first.** It is also the first week's last morning, where D112's offer and D79's 7-night landmark land:
  1. Unbought: Off and "Turn Dusk back on" only. `Flows.calm` needs entitlement, as the band already did.
  2. Bought that morning: last night's row returns, with the landmark if all 7 nights ran. Monday's card only in a week the gap changed.
  3. Personal timing from the next day (the 7th night since setup ended before today). Bought later, it can follow the purchase that day.
  - Tested in `TrialEndOrderTests` and `TimingOfferTests`.
- **Phones mid-trial.** No migration: a trial started more than 7 nights ago ends at the first reconcile after the update. Heads-ups planned under 14 nights can fire until Dusk is opened (row 295).
- **Demos** show $9.99 as StoreKit's stand-in; `<scenario>-no-price` shows the app before StoreKit answers.
- **Proposed, not built:** on the morning the free nights end, the purchase sheet could lead with the person's own 7-night sky (the Big Dipper when every night ran), with the facts already there, no loss framing and no share.
- **Assumed, for the founders:** personal timing waits a day even for someone who bought during the trial; "One purchase" sits at the price's size on the sheet.

**D122. The purchase sheet says when the App Store didn't answer** (2026-12-02; details of P-4, D34 and D87). `Purchase.buy()` used to return one `.failed` for three cases, so a purchase that never loaded (offline, or not yet set up in App Store Connect, as in TestFlight) got advice about payment details.
- **Two pages.**
  - "The App Store didn't answer / Nothing was charged. Check you're online, then try again in a minute." shows when the product lookup comes back empty or throws, or the purchase throws `StoreKitError.networkError`.
  - "The purchase didn't go through", with the payment-details advice, shows only when the App Store refused the purchase or the transaction couldn't be verified.
  - The rule is `StoreProblem.unanswered` in TollCore; the adapter only reports (`StoreAnswerTests`).
- **How it looks.** The failed page's layout and height (D87). The tile is `wifi.slash` in label2, since nothing went wrong on the person's side, so it reads apart from `xmark` without words.
- **No price yet.** "Keep it" asks for the price again first. If it comes, it shows and buying goes on; if not, the unanswered page shows without reaching for payment.
- **Testing aid, removed before launch with the activity log.** Each buy or restore that didn't finish adds a line with StoreKit's words, or "no product returned", kept in `store.jsonl` in the App Group (the latest 20). It never leaves the phone.
- **Left:** a restore with no answer still says "No purchase found" (#201); an unverified transaction's "Nothing was charged" may not be true (#202).
- **A restore with no answer (#201).** "No purchase found" needs the App Store's answer. When the sync fails and the phone holds no purchase, the restore shows "The App Store didn't answer" with the same tile, and Try again restores again. The rule is `RestoreOutcome` in TollCore, tested.
  - **Its line is "Check you're online, then try again in a minute.",** without "Nothing was charged": a restore never charges, so saying it would only raise the question.
  - **Settings and Welcome** open one small sheet (`RestoreSheet`) for both pages. Try again swaps its page in place, and both pages keep the link's room so OK sits where Try again was (#135). That moves the old "No purchase found" sheet's OK up by the room.
  - **A purchase the phone already holds** counts even when the sync failed, as before.
  - **Closing the App Store's sign-in** (`StoreKitError.userCancelled`) changes nothing and isn't logged, as closing Apple's payment sheet; before, it read as "No purchase found".
- **An unverified transaction has its own page (#202).** StoreKit can hand back a transaction it couldn't verify after the person paid, so "Nothing was charged" may be false there. Its page says only what the app knows and what to do: "The purchase couldn't be confirmed / If you were charged, restore the purchase. Restoring never charges.", with Restore purchase (the sheet's own restore) and Not now. "The purchase didn't go through" and its payment advice are now for a purchase the App Store refused, only. The rule is `StoreProblem.unconfirmed` in TollCore, tested.
  - **Restore, not Try again:** buying again after a charge the app couldn't confirm reads as paying twice, even though the App Store doesn't charge twice for a one-time purchase. Restoring is the way that can't charge.
  - **The tile is `seal`,** the purchased seal without its tick, in label2: nothing is known to have gone wrong on the person's side, and it reads apart from `xmark`, `wifi.slash` and `magnifyingglass` without words.

**D123. Dawn: Dusk open on the charger keeps the screen dark, then brightens it before the night ends** (2026-12-03, founder, in chat, #204; amends spec §2's "widgets" and "notifications" lines and D68's "No other notifications"; adds a term to spec §3). The founder asked for something like a sunrise lamp shown the way StandBy shows a clock, started on purpose, with battery health and the flows handled with care.
- **Not StandBy.** iOS gives other apps only widgets and Live Activities in StandBy. In a dark room StandBy dims them and tints them red, a widget can't set the screen's brightness, and a Live Activity that changes all night needs push from a server, which Dusk has none of (spec §9). So Dawn is a screen inside Dusk, left open overnight: while it's in front, an app can keep the screen awake (`isIdleTimerDisabled`) and set its brightness (`UIScreen.brightness`). Once Dusk leaves the front, iOS takes both back (Apple's QA1751), and nothing can bring Dusk back at dawn.
- **Started on purpose, every night.** The person turns Dawn on once (an offer in Tonight's band, or Settings › Dawn). That only adds "Start dawn" to Tonight during the night's hours; nothing starts by itself. Each night, they tap it, check the start sheet, and put the phone down. An optional reminder at bed, also switched on by the person, opens the same sheet.
- **The screen.**
  1. **Dark until dawn:** black at the lowest brightness, nothing drawn, nothing moving.
  2. **A tap** shows the time, when dawn starts and, while the block is on, "Apps locked until 7:00 am", dimly, for 10 seconds.
  3. **Dawn** starts 30 minutes before the night ends (`dawn.minutes`). A glow rises from the bottom edge and warms from deep red through amber to warm white while the brightness climbs to full. It's worked out from the clock, so starting late picks up where dawn already is.
  4. **When the night ends** the screen stays at full warm light with the time and Done for 30 minutes (`dawn.afterMinutes`). Then it hands the screen back to Auto-Lock, and iOS restores the person's brightness when the phone locks.
- **Leaving takes a hold, and the hold is all.** "Hold to leave" for 3 seconds (`dawn.holdSeconds`), counting down in words, or VoiceOver's "Leave dawn" action with a confirmation. iOS won't let an app stop the home gesture, a call or the person's own alarm, and it shouldn't. Swiping home lands on apps the night already locks, so the effort beyond the hold is the pause, as on any night (D67).
- **Battery and heat.**
  - The dark part draws only the black screen at the lowest brightness: no animation, and a check once a minute.
  - Unplugged, Dawn needs 40% to start (`dawn.startBattery`) and stops at 20% (`dawn.stopBattery`). Stopping gives the screen back to Auto-Lock so the phone sleeps as it would anyway.
  - If iOS reports the phone `serious`ly hot, the brightness stops rising. At `critical`, Dawn stops.
  - Charging itself is left to iOS: Optimized Battery Charging and the charge limit are iOS's, and Dusk doesn't touch them.
  - Apple's own StandBy keeps an always-on screen lit all night on the charger. That's a precedent, not evidence about wear. The device rows measure what a night costs.
- **Only on phones whose black is dark.** On iPhones with LCD screens (iPhone 11, SE 2nd and 3rd generation, the iOS 26 phones without OLED), black still glows, so Dawn isn't offered and Settings › Dawn says why. The list of model identifiers lives in `TollConfig`.
- **Said plainly before it starts.** The start sheet says whether the phone is charging, the battery level when it isn't, that the phone stays unlocked while Dawn is on screen, and that Sleep Focus keeps other apps' notifications off it.
- **Each night's outcome is kept,** so last night's card can say why there was no dawn: "Dawn stopped at 2:14 am: Dusk was closed" (the battery, the heat). It's one record in `state.json`, replaced each night.
- **Rules in TollCore,** tested: when Dawn may start, the light at any minute (glow, colour, brightness), the stop rules, and the record. The screen, brightness, battery and heat are read and set by one adapter.
- **Motion:** design §2.5 gets Dawn's rows. A slow rise driven by the clock, never looping. Reduce Motion warms the whole screen evenly instead of a rising glow.
- **Assumed, for the founders:**
  - Dawn is 30 minutes and has no setting for its length.
  - No alarm sound: people's own alarms ring over Dusk.
  - It needs free nights left or the purchase, like the rest of the night.
  - Hidden on LCD phones.
  - The reminder comes at bed (the lock plus the gap).
  - Settings › Dawn has a 15-second preview ("See it").
- **Decided while building it (#204):**
  - **The night's end is wake,** the sleep's end, not the lock's end after the buffer after waking (#144): full light by the time the person meant to be up. Start dawn shows from the lock until wake; the tapped screen says both ("Dawn at 6:30 am", "Apps locked until 7:15 am").
  - **The curve:** brightness climbs as the square of the rise's share (`dawn.curve`) and the colour warms as its 1.5th power (`dawn.warmthCurve`), so the first minutes are a low deep-red glow, amber comes two thirds of the way in, and warm white at the end. The glow's edge climbs evenly; the whole screen takes the colour later still (the fourth power: a fifth of the way at 20 minutes, half at 25), so its top stays dark while the glow rises, as the sky overhead does. 10 minutes in, the brightness is 11%; 20 minutes in, 44%. The first renders, with the colour and the wash moving evenly, read as an orange screen gone muddy brown.
  - **Stopped by the battery or the heat,** the screen stays black at the lowest brightness and goes back to Auto-Lock, so the phone sleeps as it would anyway; a tap says why. The person's brightness comes back on Hold to leave, Done and the morning's end, while Dusk is in front; after the home gesture, iOS restores it when the phone locks.
  - **A run left open** (Dusk ended without going to the background first) is recorded closed the next time Dusk comes to the front.
  - **The state file** is schema 6, with `dawn` (`on`, `reminder`, `run`). `minReader` is 6 while Dawn or its reminder is on: an older build would drop them, and Start dawn with them.
  - **The reminder** is `dawn-<epoch>` beside the heads-ups' `headsUp-<epoch>`, for the same 7 nights ahead (`headsUp.nightsAhead`). Handing iOS a plan replaces everything pending, so both go together, from the app and from the monitor's turn on Monday.
  - **A battery level iOS can't report** (the simulator) doesn't stop Start; an unknown thermal state counts as serious.
  - **Words:** the chart's "the phone stays unlocked" became "The phone won't lock by itself while Dawn is on screen": "unlock" is a word Copy keeps off screens (D65).
  - **The rise's colours** are their own tokens (`DawnColor`, design §2.3), the same in both appearances: true black, then `#6E160A`, `#E88A2C`, `#FFEBCC`. During the rise, a tap's words sit on a patch of black so they stay readable whatever the light behind.
  - **Settings' Dawn row** sits under Heads-up in "Is everything working?", with the night's other settings.
- **Decided after (#207):**
  - **Upright on a stand: only the words turn.** Dusk stays portrait-only, and the Dawn screen doesn't ask iOS to turn: that would bring the system's rotation animation, which design §2.5 doesn't have, and turn the glow with it. Instead `DawnDevice` reads how the phone stands (`UIDevice` orientation), TollCore's `DawnUpright` turns it into quarter turns (tested), and the tap's words, and the morning's time and Done, are laid out in the screen's height and turned upright. The black and the glow stay as they are: they look the same either way, and the glow keeps rising from the phone's bottom edge.
  - **The morning's words turn too,** though the ticket named the tap's: on a stand on its side, the time at wake read sideways just the same.
  - **Read only while words show,** after a tap and in the morning's light, then iOS stops reading it, so the dark part still draws nothing and reads nothing new. The first tap of a night can show the words as drawn for a moment, until iOS's first reading; after that the last stand is kept.
  - **Flat or unknown keeps the last stand:** a phone tipped back off its stand to be tapped keeps its words where they were. Upside down turns them half way.
  - **No motion:** a new stand takes effect at once. §2.5 says so in a row of its own.
  - **Settings › Dawn hides the tab bar,** as Settings › Sleep does (D117). It isn't an editor, but it holds the night's own settings, and See it, pushed from it, already hid the tabs, so they came and went on the way in and back.

**D124. The founders confirm what D117 to D123 assumed** (2026-12-06, founder, in chat: "Im good with your decisions"; confirms D117, D118, D121 and D123).
- **D117:** no tab bar while Settings › Sleep is open; Back to Settings brings it back.
- **D118:** Tonight points to the insight rather than restating its minutes. The later case is told as the model's fact about earlier starts. The insight leads Your sleep, above the measures. The learning footnote shows whenever timing is on and nothing is found. An insight still shows after timing is switched off. The range is the model's 90% range, worded "Likely".
- **D121:** personal timing waits a day even for someone who bought during the free nights; "One purchase" sits at the price's size on the sheet.
- **D123 (Dawn):**
  - 30 minutes, with no setting for its length.
  - No alarm sound.
  - It needs free nights left or the purchase.
  - It's hidden on LCD iPhones.
  - The reminder comes at bed.
  - Settings › Dawn has a 15-second preview.
  - As built: full light comes at wake, before the lock's own end after the buffer.
- **D119's assumption** (the site links the public repo) was already replaced by D120, which took the link away.
- **Still open:** the device rows (#206 for Dawn, and the protocol's unrun rows, #208), which a local test agent will run on the founder's phone.

**D125. The app icon is Horizon** (2026-12-06, founder, in chat). The Toll-era ring is replaced by the last light over the land, under the evening sky, with one star, in design §2.3's sky palette.
- **Chosen over the alternatives.** The other concepts were the Big Dipper, a doorway and a quarter moon, and three sharper versions of Horizon itself. The founder saw them all on a mock home screen beside common apps and chose the original Horizon.
- **The trade-off, accepted.** It's a soft picture among crisp single shapes, so it stands out on a home screen. It isn't out of place for being dark, since several common apps are dark tiles too.
- **Format.** The asset catalog's three 1024 PNGs: default (opaque), dark (transparent background) and tinted (grayscale). Sources are in `docs/icon/`, with the art also split into two layers for a later Icon Composer `.icon`, which needs a Mac.

**D126. Dawn in the listing, the store screenshots and the site** (2026-12-06, #211; follows D123).
- **The listing** (`docs/app-store.md`) says what the screen does and when, with its numbers, and where it isn't offered (iPhone 11 and SE). Nothing about sleep, waking well or mornings. Its bullet sits after the helpers before sleep, in the order a night runs. The promotional text leads with Dawn (167 of 170 characters). The keywords gain "sunrise" and "dawn" and lose "phone", which the subtitle has.
- **The review notes** get a Dawn paragraph (the screen's brightness and Auto-Lock, and what it reads), the reminder joins the heads-up under Notifications, and the purchase's list names Dawn. "Start my 14 free nights" in the HealthKit steps was left from D78 and is 7 again.
- **The privacy page** lists what Dawn reads on the phone: the model identifier, and the battery level, charging state and thermal state when it starts. The label stays "Data Not Collected".
- **The screenshot** is the rise 20 minutes in, after a tap (`dawn-rise-20-tapped`, added in #212), 7th of 9, after Before sleep. The first three (evening, locked, morning) keep their places, since search results show only those, and the night's optional parts sit together. The store set has no captions, and the rise alone has no words, so the tap's words say what it is. Rendered at 6.9" with `full_size` on `iPhone 17 Pro Max`.
- **Found:** the review notes are about 7,900 characters with Dawn, and were about 7,000 before. App Store Connect's Notes field takes 4,000, so they need trimming before they can be pasted whole (#213).

**D127. The block screen reads the state where it can't coordinate, says only what it knows, and fits iOS 26's buttons** (2026-12-06, #218; amends D32, D67 and D84 on the block screen, and spec §7's block screen).
- **Found, the words.** On v0.2.67, at 4:27 pm with a Study block on, the block screen read "Blocked" and "This app is blocked for the night. 3 of 3 pauses left this week." over the moon. `ShieldText` says that only when it is given no block, and the extension gives none only when it finds nothing in `runtime.active`. The engine isn't the cause: every path that shields (a new block saved inside its hours, an edit, the monitor's window start, the app's reconcile) sets the block's id and end in `runtime.active` in the same write as the shield's plan, and the file is written before the shield is applied (checked through `Coordinator` with fake ports). So the extension read a state without it. `DuskStore.load()` turned a read that failed into an empty `DuskState`, which reads as nothing on and 3 of 3 left.
- **The likeliest failure** is the coordinated read. ShieldConfig runs in a tighter sandbox than the other extensions: it may not write the App Group (D41), and developers report Core Data and SwiftData stores in the App Group failing there with permission errors while a plain JSON file reads. `NSFileCoordinator` reports a refusal by never calling the reader, which `CoordinatedFile` takes as unreadable. Data protection isn't it: the phone was unlocked, and the file has the default class, readable after the first unlock. Not proven on the phone: device row 317 reads Console for it.
- **The fix.** `DuskStore.loadIfReadable()` reads through `CoordinatedFile.snapshot`: coordinated where it can, otherwise the file as it lies. That's safe because every write of `state.json` replaces it whole (written beside it, then moved over), so a reader gets the old file or the new one, never half. Writes still coordinate. ShieldConfig reads through `loadIfReadable()` and logs "state unreadable" (subsystem `com.advan.toll`, category `shield`) when it still gets nothing. `ShieldReadTests` fails without the fallback.
- **Neutral words.** The block screen gives a reason only for a block it knows is on. If the state can't be read: "Blocked", "This app is blocked." ("This site is blocked."), no pause count, no dots, the moon, and "Use a pause" still offered, since the sheet it opens says so if none are left (D47). If the state is read but nothing is on (a shield left up, B-4): "Blocked" and "This app is blocked. 3 of 3 pauses left this week." The words for a block that's on are unchanged.
- **What iOS 26 does with the buttons,** sampled from the founder's screenshot. The title (#EDECE6) and subtitle (#A9A69F) are drawn in our colours. The background is iOS's #222222, not our #131210. "Never mind" is a capsule in our amber (#E9B96E drawn as about #E1BB79) with a white label, not our #1C1408. The second button is iOS's own grey capsule (about #40403F), as narrow as the first, with our label colour. Apple's `ShieldConfiguration` documentation and the iOS 26 release notes say nothing about it; one other developer reports the same on a real iPhone (the background honoured, the label drawn white whatever colour was given). Dusk's minimum is iOS 26.5 (D2), so every phone draws it this way.
- **"Never mind"'s colour.** White text reaches 4.5:1 on a background of relative luminance 0.183 or less; the dark `onAccent` #1C1408 (luminance 0.0076) needs 0.209 or more. No colour does both, so the choice is white-safe: iOS draws white. `#8A5D1E`, a deeper amber in the accent's hue (luminance 0.133): white on it is 5.73:1, and the label passed now, `onAccent`'s light value #F6F4EF, 5.21:1 if iOS honours it; #1C1408 would be 3.18:1, so it's no longer passed. Before: white on #E9B96E, 1.81:1. The margin allows a lift like the one iOS gave #E9B96E. The capsule against iOS's #222222 is 2.78:1; its words name it. Considered: the light accent #744C0B (white 7.55:1), which reads brown on grey; #9C6B24 (white 4.62:1, the dark label 3.94:1), too close to the line for either.
- **The second button is "Use a pause"**, the founder's suggestion. At the size iOS drew "Open Dusk" (about 83 pt), it's about 95 pt, beside about 89 pt for "Never mind", which fits the same capsule on one line; "Open Dusk to pause" was about 152 pt. It answers "N of 3 pauses left this week." above it. Dusk opening is no longer in the words; the move to the app says it. Its label is `label2`'s increased-contrast value #C2BEB6: 5.60:1 on iOS's capsule, where #AAA69E was 4.28:1. If it wraps on the phone at the default text size, "Pause" is next.
- **Docs:** spec §7's block screen, design §2.3 and §2.6, `docs/flows/pause.md` and `data.md`, `docs/app-store.md`, device rows 314 to 319. The website's support page quotes "Open Dusk to pause" too; it changes in the site's own repo when this ships.

**D128. The review notes fit App Store Connect's Notes field** (2026-12-07, #213; follows D126's finding).
- **What.** The notes in `docs/app-store.md` go from 7,845 characters to 3,569, counted as pasted (newlines included, no bold), under the field's 4,000 with room for a change. Every capability in its table still has a sentence in the notes, so no attachment is needed; the table names each one's paragraph.
- **Kept:** what Dusk is, a personal self-control tool with individual authorization; the steps to a block now; the purchase, how to test and restore it, and why reinstalling doesn't restart the free nights; the extensions and the App Group; location as home or away, the home point only; Health, read-only and optional; the breathing tone; Dawn's brightness and Auto-Lock, started by the person; the heads-up and the reminder at bed; encryption.
- **Cut, since the reviewer sees it in the app or it isn't about review:** Sharing; the buffers' weekly rule and the monitor's daily wake; the pause's sheet, regret window and refill day (one line stays); Welcome's terms quoted, with a price the app no longer writes (D121); the helpers' list; the Health walkthrough; the reminder's words; the closing line on when a night ends (Location keeps the part about leaving home).
- **Corrected:** Dawn stops at 20% only unplugged (`DawnRules.check`); Dawn names the phones it isn't offered on, so a reviewer on one knows why it's missing; the opening says the person can also set other blocks' hours (D29).

**D129. Before bed's breathing tone is a soft held chord** (2026-12-09, #221; amends D85's tone).
- **Chosen by the founder,** who found the sine sliding from 196 to 262 Hz with each breath unsettling: sample B of five sent (today's tone and four others).
- **The sound.** An F major chord (F3, C4, F4, A4) whose pitch never moves, each note doubled slightly sharp for a soft chorus (`helpers.chordHz`, `chordWeights`, `chordDetune`). Only the loudness follows the breath, from 20% of its top at the bottom of a breath (`loudnessFloor`, replacing `swell`) on `Breath`'s eased curve (`fill(at:)`, was `pitch(at:)`). The notes are a choice of sound; nothing here or in the app claims anything about what a frequency does.
- **Unchanged:** the pace, 4.5 s in and 5.5 s out, about 6 breaths a minute; the 3 s fade-in and 15 s fade-out; the length; how it plays (D85).
- **No louder.** The voices' weights add up to 1 (`Chord`), so the chord's peak is never past `loudness`, the old sine's peak. Re-made offline with the player's steps, it matches sample B.
- **Words:** "Breathe in as the tone gets louder, out as it gets softer." Device row 320.

**D130. No shield outlives its night, nights lock with Dusk unopened, and Off runs nothing** (2026-12-09, #224; amends D14, D69, D100 and D127; follows D12, D13 and D92; revised after an independent review).
- **Found, from the app review, each checked in the code:**
  - A wake that couldn't read the state file did nothing (`Coordinator`). Before the first unlock after a restart that's every wake, so with the phone off or restarted across the morning, the shield stayed until a tap on the block screen, opening Dusk, or the noon wake, which ran only while a buffer grew. Meanwhile the block screen said "Blocked until 7:00 am" at 9.
  - DeviceActivity's schedules were registered once and never checked. If iOS dropped them (Screen Time access removed and given back, a restore), nights stopped locking without a word until the hours were edited.
  - A night that didn't lock for any reason other than Screen Time off said nothing the next morning (D69).
  - With nothing on, the clock set to tomorrow morning, Dusk opened and the clock set back skipped tonight: its start was before the last end noted (D13).
  - A deleted block's place stayed stored and watched by iOS, and counted toward the 20, which then refused new places.
  - After the free nights, unbought, the schedules and the place watch kept running with nothing to block.
- **A wake after a night's end lifts the shield though it can't read the state** (`NightEnd.liftsUnread`). The window's end, the sweep's wakes and the noon wake lift it when no window Dusk registered holds now. The windows come from DeviceActivity's names, which carry their times (`registeredWindows`). A window's start, a pause, a place event and the app never lift what they can't read.
  - An empty list of names is a read that failed: Dusk's own activity just woke the monitor. Then the windows come from `windows.json`, which whoever registers the schedules writes beside the state without data protection: clock times only. ShieldConfig never writes it.
  - With neither read, the windows are unknown and the shield stays. The shield is one store for every block, so lifting blind could end another block's night: the review's case was an Evening block to 12:30 am, whose sweep ends at 2:31, inside a night to 7 am, after a reboot at 2:00. Known to be none (the file says so), it lifts.
- **The sweep wakes three times** (`NightEnd.sweep`, `TollConfig.sweep`; amends D14). One interval from a minute after the window's end, two hours long, with its warning 15 minutes in: wakes at 1, 16 and 121 minutes. The end is the last chance for a phone that was off or locked through the first two.
  - Chosen over a third activity per window (8 × 3 + 2 is over DeviceActivity's 20) and over one morning activity for the night alone (other blocks' ends would have none). The warning is the form the pause already relies on (D31). Both later wakes log `sweepEnd`, so no new cause and every build reads the lines. Row 324 checks that the warning fires on a repeating schedule.
  - Existing installs get the longer sweep at their first launch of this build, by the check below (row 328).
- **The noon wake runs every day** once set up, with free nights left or bought (amends D100's "stops it when both are fixed"). It's the last wake after a morning whose wakes were all missed. Still one activity: 8 × 2 + 2.
- **The block screen never claims a time gone by** (amends D127). A block whose end has passed isn't on, so a shield the morning's wakes missed reads "Blocked" and "This app is blocked. N of 3 pauses left this week.", the words D127 gave a shield left up.
- **The app checks the schedules.** At every launch and foreground the engine hands the windows to the adapter, which compares DeviceActivity's activities and their times as whole minutes (start, end, warning) and repeats, so iOS handing back 105 minutes as 1 hour 45 is no change,, starts what's missing or different, stops the rest, and leaves the rest alone. The monitor's wakes still hand them over only when they change: starting a schedule inside its interval wakes the monitor at once, and an empty answer from DeviceActivity would loop. The adapter logs each start (`com.advan.toll`, `schedule`).
- **A night that didn't lock is said** (`MissedNight`, `TonightBand.Item.missedNight`; amends D69 for this case). Last night was due, Dusk was on (free nights left or bought, the night switched on), and no line shows it locking. None says the person was away or Screen Time was off, and the log reaches back before the night. What held going into the night holds through it: when the last line before it was Off or had Screen Time off, nothing is claimed, since those nights log no line of their own (the night before a purchase, Screen Time given back before Dusk was opened). For a night at home with Always, the last line before the night says the phone was home; without one, nothing is claimed.
  - Tonight's band shows a problem note, "Last night didn't lock. Dusk has set it up again.", with the night's moon, from the night's end until the next lock. It names no cause and blames no one. Opening Dusk has just checked the schedules, so "set it up again" holds. No last night's row, as before.
  - D69's silence stays for a night the person chose: away, Screen Time off, Off.
  - Known false claim, accepted: a TestFlight build below the file's `minReader` logs nothing (D92), so after updating, its nights read as not locked. TestFlight only.
- **Setting the clock forward and back can't skip a night** (`Engine.trustedNow`, `TollConfig.clock.jumpMinutes`, 5). A wall clock more than 5 minutes ahead of the anchored time was set forward. The anchor it was set from is kept beside D12's (`runtime.clockJump`, with the time the clock was found at), and night ends are noted only up to the real time it reads, however many reconciles run and whatever starts meanwhile. D12's anchor is renewed as before.
  - When the clock comes back within 5 minutes of real time, the kept anchor becomes the anchor, so a block that started by the forward time (the night, or Study by a forward weekday) ends by real time.
  - When real time reaches where the clock was set, the jump is let go: a clock that was wrong and put right lags its night ends only by the correction, and never holds a night (it isn't D12's anchor).
  - After a restart there is no anchor to read real time from, and the jump is let go: the wall clock decides, as in D12.
  - Tested: forward into the night and back; forward into Study's hours, opened twice, and back; two jumps and back; a slow clock put right.
  - A first version kept D12's anchor instead while nothing was on; the review found three ways round it (a forward time inside the night, a second reconcile, two jumps), and that version is replaced.
  - Schema 8 for the new field; step 7 → 8 adds nothing and `minReader` stays, since a build before it loses only this guard. Fixture `v8.json`.
  - Unknown: the anchor's boot id is read from `kern.boottime`. If iOS moves that when the clock is set, every clock change loses the anchor, and D12 and this both fall back to the wall clock. Row 325 shows it.
  - A clock set back during the night still holds the shield until iOS's end callback by the clock, an hour or two late, or the first tap. DeviceActivity runs by the clock, and nothing else wakes the monitor. Row 325 notes when.
- **A place no block uses is forgotten** (`Engine.forget`), with its presence and any held move. This covers a deleted block, a block moved to another place or to Anywhere, and a held edit when it applies. Only the places a change lets go of: the editor saves a new block's place before the block, and a wake may come between. iOS stops watching the place, and it stops counting toward the 20.
  - Home stays after "Use anywhere", as set-home.md says. Setting home again makes a new place, so one old Home can stay.
- **Off runs nothing.** After the free nights, unbought, no window, sweep or noon schedule is kept and no place is watched. The purchase, in the app, brings them back at once.
  - Each place's last presence is kept while it isn't watched, rather than cleared: cleared, the heads-up and the night after the purchase would wait for iOS's first word on the place. Row 330 checks that CLMonitor reports the place afresh when it's watched again.
  - Trade-off: the seventh night's sweep is stopped at its window's end, so that night is recorded when Dusk is next opened, as every night is (D92). An approved Ask to Buy already waited for Dusk to open (purchase.md).
- **Docs:** architecture's scheduling, `docs/flows/tonight.md`, `permissions.md`, `purchase.md`, `blocks.md`, `before-bed.md` and `data.md`; `windows.json` in `data.md`; render `home-morning-missed`; device rows 321 to 330, and row 208's expectation now that the noon wake runs every day.

**D131. Ready to submit: privacy manifests, Apple Maps named, the night log out of backups, the location prompts, Screen Time's line** (2026-12-09, #225; amends D42's wording in the listing and the privacy page, and D68's location purpose strings).
- **Privacy manifests.** `PrivacyInfo.xcprivacy` in each target's folder: no tracking, no tracking domains, no collected data. The app declares UserDefaults with CA92.1 (its own standard defaults: the appearance, whether Always was asked, the stars seen, and the demo's keys; no App Group defaults, D11) and system boot time with 35F9.1. Each extension declares boot time alone: `SystemClock` reads `kern.boottime` to tag the monotonic clock with its boot (D12), and the Monitor and ShieldAction run it at every wake. ShieldConfig and Report never call it, but they link the same TollCore, and a declaration costs nothing where an undeclared symbol can hold up an upload. Nothing else on Apple's list is used: no file timestamps, disk space or keyboards. Each target's folder is synchronized, so the file is copied by its type into its own bundle with no line in `project.pbxproj`; CI now checks that the app and all four extensions carry one, so a manifest that stopped being copied fails the build instead of showing after an upload. Device row 331 reads the upload's warnings and Xcode's privacy report.
- **Apple Maps is named.** The map (its tiles, for the area shown) and place search (the words typed) are the app's only network requests beyond StoreKit. The listing's last line was "Nothing you do in Dusk leaves your phone", which wasn't true of them; it's now "No servers. We never see your data. When you set a place, the map and your search come from Apple Maps." The review notes say the only requests beyond StoreKit are MapKit's map tiles and place search ("No push." went to keep them under 3,600 characters, at 3,597; "Local only" says it. Merged with D136 and D137's notes they came to 3,605, so the opening's "network requests" became "requests", back to 3,597). The privacy page says, near its top, that apart from Apple's own services nothing leaves the iPhone, names Apple Maps as the one met inside Dusk, and says what goes to it. The label stays "Data Not Collected": the developer and its partners receive nothing, and Apple's service answers the request. The website's product page and privacy page change with it, in the site's own repo.
- **The night log and the model file stay out of backups.** `nights.jsonl` holds Health's sleep once a correction lands, and `model.json` is worked out from it; both sat in the App Group, which iCloud Backup and computer backups copy. `AppGroup.keepOutOfBackup` sets `isExcludedFromBackup` on a file that exists (Darwin only). `NightLog.record` and `correct` set it after every write, and the app's record on each opening marks a file from an earlier build. `ModelStore.refresh` sets it at every opening, since its atomic write replaces the file and the mark with it. The state file, the activity log and the kept copies stay in backups, so a restored phone keeps its blocks, places and settings; Health's sleep isn't in them. **Cost:** a restored or new phone starts the night log again, so Your sleep, its trends, the buffer suggestion, personal timing's evidence and the older part of the sky start again too. `BackupTests` (on CI's Mac) check the monitor's first line, a file from before, a correction and a replaced file. Device row 334 checks a real backup.
  - **Setup's draft too.** D133, merged after this was written, keeps setup's progress in `setup-draft.json` in the app's Application Support, which backups copy, and the draft holds what Health suggested (`estimate`) once Use Apple Health is chosen. `SetupDraftFile.save` sets the mark after every write, since its atomic write replaces the file. `BackupTests` checks two saves in a row; row 334 checks a backup taken mid-setup.
  - **Confirmed by the founders** (2026-12-09): Health-derived files stay out of backups, since guideline 5.1.3 says apps may not store personal health information in iCloud. Keeping Dusk's own history across a reinstall or a new phone through the iCloud Keychain is #250.
- **The privacy page** gains a Backups section saying what a backup has and what it hasn't, the night log and Health's section say they're left out, and Screen Time's tokens are "sent nowhere" (a backup has the state file they're in). The date is 9 December 2026.
- **Location purpose strings** say what the permission is for wherever it's asked, Set home or a block's place in the editor, and that the places stay on the iPhone. While Using: "Dusk uses your location only to tell whether you're at a place you set, like home. It keeps only those places, on your iPhone, and never records where you go." Always adds "so your night or another block can start when you get there and stop when you leave, even when Dusk is closed". Neither says nothing leaves the phone, since a map shown around that place comes from Apple Maps. Rows 332 and 333.
- **Screen Time's step** gains a line under its row, with the privacy hand as on Fit and the home map: "Dusk can't see which apps you use, for how long, or even the names of the ones you choose." (`Copy.Setup.screenTimePrivacy`). Row 335.
- **Not done here:** moving `model.json` and `store.jsonl` out of the App Group, so the extensions couldn't read the model file at all, needs a migration step and buys little once neither leaves the phone; Welcome's offer keeps "No subscription. No account." without "No servers."

**D132. The heads-up only when chosen, at most once a night, and Dawn's reminder kept in the gap** (2026-12-09, #226, from the app review; amends D72's "on by default once allowed" and "it shows only while iOS hasn't been asked").
- **Chosen, not allowed.** `DuskState.headsUp` is the person's answer, off until they give it: "Turn on" on Tonight's offer or Settings' switch. Before, it was on by default, so once iOS allowed Dusk's notifications for any reason (Dawn's "Remind me at bed" asks iOS too), the heads-up started every night, even after "Not now". Tonight's offer now shows until it's answered, whatever iOS has said; "Turn on", "Not now" and Settings' switch each put it away. While iOS's prompt is up after "Turn on", the offer stays in place, as before.
- **People from before.** Schema 7. A file's `true` may be a choice or only the old default, and the file can't tell them apart, so step 6 → 7 leaves it unsettled (`headsUp` missing) and keeps `false`. The app settles it once, the first time it reads iOS's answer (`HeadsUp.settle`, at launch and every foreground): only the heads-up and Dawn's reminder ever ask iOS, so with iOS asked and the reminder off the person turned the heads-up on, and it stays on; otherwise it's off, and offered again unless it was put away. Until then nothing is planned or offered. A build from before reads a missing value as on, as it always did, so `minReader` stays. Fixture `v7.json`; `v6.json` moves to the past shapes.
- **Once a night.** Every reconcile writes the next heads-up's time and night as the state plans it (`runtime.nextHeadsUp`), sent or not, and once that time passes the night is kept (`runtime.headsUpNight`): no later plan gives it a second, though its lock moves later afterwards. Unsent ones count too, so a night is never warned late. A plan made from a file without a reconcile counts a passed mark the same way.
- **Away from home.** While the night waits for home and the phone is away, by the lock's own rule (`Engine.isAtPlace`, so without Always it runs anywhere, D37), no heads-up is planned. Leaving or reaching home is a command like any other, so the plan follows it; iOS relaunches a closed Dusk for the region event (D10), and the launch now reads iOS's answer so the plan can go. Away at the heads-up's time and home before the lock, the night locks without one: a heads-up is never late.
- **Dawn's reminder in the gap.** Every plan replaces everything pending, and plans are made in the gap whenever Dusk opens or sends a command. The night is on then, so the reminder's plan started after tonight's end and dropped tonight's bed. It now keeps tonight's bed while it's still ahead, on tonight's hours, and the nights after follow a held edit.
- **Not done:** saying "if you're home" in the heads-up's body. With the plan following presence it would only say what's already true.
- Device rows 336 to 345.

**D133. Setup and the purchase: a plain Not now, honest outcomes, saved progress, and what to expect** (2026-12-09, #227, from the app review; details of P-4, D33, D68, D87, D122 and #144).
- **The offer's Not now.** The purchase sheet's offer had Keep it and Restore purchase; the only way to decline was a swipe, which not everyone finds, and at accessibility sizes the sheet fills the screen. "Not now" now sits beside "Restore purchase" under Keep it, the same quiet link at the same size, and closes the sheet. At accessibility sizes the two don't share a line: Restore purchase scrolls under the terms (as the price does) and Not now keeps the link's place, so Keep it stays on the line every outcome's button uses (D87). The words are the outcome pages' own: no confirmshaming.
- **Welcome's "Buy it now" says what happened.** It ignored the answer and moved on to setup, so a purchase waiting for a parent, refused, unanswered or unconfirmed looked like one that went through. Now bought or closed goes on as before (#144); anything else shows the purchase sheet's own page over Welcome, at the board's 374 (`WelcomeBuySheet`), and setup goes on when it's closed. Try again and Restore purchase work there as on the sheet. The rule is `PurchasePage` in TollCore (which page each answer lands on, and Welcome's `welcome(_:)`), tested; the purchase sheet uses it too, and both draw the pages from one view (`PurchasePageView`).
  - **Ask to Buy over Welcome** says "You can use your free nights until then.": before Done they haven't started, so the sheet's "continue" wasn't true. With the free nights used, it's the sheet's own line.
- **Setup's progress is kept** (`SetupDraft`, `SetupDraftFile`). Closing Dusk, a crash or iOS ending it while the person is in iOS Settings used to send them back to Welcome. The step and every choice (times, weekends, both buffers, Health and what it found, the apps' encoding) go into `setup-draft.json` in the app's own Application Support on each step and after the apps are picked, and are removed at Done. Chosen over a field in the state file: nothing in the App Group changes, so there's no schema, migration or fixture, no extension can see it, and nothing arms until Done, as before.
  - **It reopens where it was, short of what no longer holds:** hours that can't be locked go back to Your sleep, Screen Time turned off meanwhile to its step, apps that can't be read back (or are over the limit) to the apps. Tested.
  - **A draft that can't be read is removed** and setup starts at Welcome, which is all that was ever lost before.
- **No price at night** (`Selling`, D33). The pill already hid while anything blocked or away, but Settings' Free nights row showed the price at any hour, and after the free nights Tonight's Off card did too. Now neither shows it while anything blocks or inside the night's lock hours; the count stays, and the Off card stays as "Turn Dusk back on" without its price, still opening the sheet for someone who chooses to. The pill follows the same rule.
- **The category warning.** The apps step's note adds "Leave out anything you need at night, like maps, rides or an authenticator.", since a whole category, which the note suggests, can catch one. The night's apps screen on Blocks has the same line; other blocks don't, since it's about the night.
- **What to expect.** Each in one line where it fits. The apps step's subtitle adds "A blocked app says when it opens, and offers a pause.", beside where the apps are chosen. Ready, on a fresh start, adds a footnote under tonight's facts: "The first few nights may feel harder than later ones." Both on Ready pushed its last line under Done at the default size, and Ready is meant to read whole there, so the preview moved to the apps step, which has room.
- **The home map asks from a button.** It fired iOS's While Using prompt a second after opening, over its own privacy line. Before iOS has been asked, the button is now "Find my location" and the prompt follows the tap, as on Allow Screen Time and Allow location. Already allowed, it finds where the person is as before.
- **Apps that can't be read back** (`Block.appsLost`). After a backup restored to another iPhone, or an iOS that can't read the old encoding, a block's selection can read back empty while its stored counts say it holds apps: it would shield nothing and nothing said so (data.md's risk 8). The app compares the two at each look (only the Screen Time glue can read a selection); the night gets Tonight's problem note "Dusk can't read your night's apps on this phone. Choose them again." with Choose apps, and Blocks' rows say "Choose apps again". Not caught: a selection that reads back with tokens iOS no longer honours. Device row 353.
- **Permissions turned off later.**
  - **Notifications:** with the heads-up on and iOS refusing, Tonight shows the refused answer's card at a calm time, not only straight after the offer. Its second action is now "Turn off" (it was OK): it turns the heads-up off, since it can't come, and the card doesn't return; Settings turns it on again. Open Settings and allowing them clears it too.
  - **Health:** iOS never says whether reading was refused, so nothing can tell revoked access from no data. Your sleep's empty line and Fit's asking line now name it as one cause: "A watch or sleep app adds it; if Dusk's access is off, turn it on in the Health app." and "That happens without a watch or sleep app, or with Dusk's access to Health off."
- **Not done:** finishing setup inside tonight's lock (choosing whether it starts tonight or tomorrow) waits for the founders.
- **For the founders:** Fit Dusk to your sleep has "Use Apple Health" and "Set my hours myself" side by side on the screen before Health's prompt. Read as a feature choice it's fine; read as a pre-permission screen it offers a skip. Left as it is until you say.
- **Renders:** `welcome-buy-pending`, `welcome-buy-unanswered`, `home-apps-lost`, `home-paused-night`, `home-heads-up-refused`, `set-home-ask`. Device rows 346 to 355.

**D134. Sleep help, Dawn says it makes no sound, and Dawn hands the brightness back gently** (2026-12-09, #228; amends D123's start sheet, its Settings › Dawn note, and how it gives the brightness back). From the app review.
- **Sleep help, in Settings › Help,** under How it works: a row with `stethoscope` that opens a sheet like How it works, three short paragraphs and Done.
  - "Dusk isn't a treatment for insomnia or any other sleep disorder."
  - "If trouble sleeping keeps coming back, talk to a doctor. Ask about CBT-I, cognitive behavioural therapy for insomnia."
  - "Awake in bed for a while? Get up and do something quiet in dim light. Go back to bed when you feel sleepy."
  - **Where, and where not.** In Help, where someone looks for it, and in the listing and the site's support page. Not in setup: it isn't a step, and setup is about the night. Not on Tonight or the helpers' pages either, for now: Before sleep's word game page is already full at its fixed height, and Dusk has nothing on screen for the middle of the night but Dawn, which stays dark. A line on the word game page is the next place if the founders want the advice nearer the bed.
  - **Calm on purpose:** no warning colour, no symptoms list, no claim about how well anything works. The words are in `Copy.Settings.sleepHelpLines`; `HowItWorks` and Sleep help share one sheet (`HelpSheet`).
- **Dawn isn't an alarm.** The offer ends "It makes no sound, so keep your alarm set."; the start sheet has a fact of its own, "Dawn makes no sound. Keep your own alarm set.", led by `alarm` (the wake glyph: the person's own alarm); Settings › Dawn's note says the same.
- **The screen faces the person.** The start sheet's phone fact is now "Leave the phone facing you. It won't lock by itself while Dawn is on screen."; Settings › Dawn's note says "plug in your phone and leave it facing you".
- **Sleep Focus is only if they use it:** "If you use Sleep Focus, other apps' notifications stay off the screen." Dusk can't tell whether a Focus is on. The start sheet has four facts now and is 590 pt tall (was 520), so the last isn't under Start.
- **Leaving in the dark part is dim.** Hold to leave (or VoiceOver's Leave dawn) before the rise used to put back the brightness saved at bed at once: a flash in a dark room. Now, in the dark part, Tonight comes back at `dawn.leaveBrightness` (10%), or the person's own if that's dimmer. From the rise on, and on Done and the morning's end, it's the person's own, as before. iOS puts the person's own back the next time the phone locks and unlocks (Apple's `UIScreen.brightness` documentation: changes "remain in effect until the person locks their device"). The rule is `DawnLight.handBack`, tested (`DawnHandBackTests`). The hold stays: D123 chose it, and a tap on the dark screen shows the time, so a single tap can't be the way out.
- **The home gesture during the rise or the morning.** Before, Dawn gave back only Auto-Lock when Dusk went to the background, so other apps ran at Dawn's brightness (full, in the morning) until the phone locked. Now the Dawn screen hands the brightness back when its scene turns `inactive`, which comes before `background` on the way out: the person's own from the rise on, dim in the dark part.
  - **What Apple says.** Brightness set by an app lasts until the phone locks, even after the app closes; an `inactive` scene is still in the foreground and "might be ... visible in the app switcher", and UIKit calls `sceneWillResignActive` "before transitioning your app to the background state". Nothing in the documentation says brightness can't be set while inactive, and nothing promises the change lands before the home screen shows. So it's built, and device rows 357 and 358 find out. If iOS ignores it there, the fallback is what D123 had: iOS restores the brightness when the phone locks.
  - **Inactive isn't only leaving.** Control Center, Notification Center, the app switcher and a call make the scene inactive too. The brightness goes back while they're up, and Dawn's is set again when Dusk is active (`DawnSession.active`, as before). The person's saved brightness is kept through this (`DawnDevice.handBack` doesn't clear it), and Auto-Lock stays off until Dusk really leaves.
- **Tunable:** `dawn.leaveBrightness` 0.1 (spec §10). A guess: device row 356 checks it reads in a dark room without glare.
- **Docs:** `docs/flows/dawn.md`, `docs/flows/settings.md`, design §2.6's symbol rows, spec §10, `docs/app-store.md` (a line in the description and in Dawn's bullet), `docs/renders.md` (`settings-sleep-help`), device rows 356 to 360, and row 307's expectation. The website's support page gets the same Sleep help answer and Dawn's no-sound line in its own repo.
- **Spelling:** "behavioural", the Canadian spelling: the App Store's primary locale is English (Canada).

**D135. The week's changes are said before their night, with the time, the nights and why; Keep fixes; growing stops at 60** (2026-12-09, #229, from the app review; amends D76, D83, D99, D101, D107 and D112).
- **The week's turn decides both.** The buffers are judged at Monday noon as before (D100). Personal timing now draws a week's start only from that turn on (`TimingRules.ask`): a draw on Monday morning would be undone or moved by the buffer judged at noon, and the card couldn't say the week's lock once. A week still starts on the first opening after the turn, 90 min or more before a lock; nights before it run at the person's own time, as a week the app isn't opened in does (D107). The model and its artifact are unchanged.
- **Monday's card says the whole lock.** Title: "This week, apps lock 75 min before sleep", the minutes the lock really starts before sleep, the week's start included, so they agree with the hero's time (D112 left the card on the buffer alone). Detail: the week's nights ("Mon 14 Dec – Sun 20 Dec"), tonight's time ("9:15 pm tonight"), then why: "Up from 30 after a calm week"; with a start held, "30 min earlier than your own time, to learn what helps" and "Your own time is 45 min before sleep, up from 30 after a calm week". An ease still gives no reason (D65). It shows from the turn until Tuesday noon, as before.
- **A held start has its own card** (`TonightCard.timingWeek`, kind night, the timing glyph): the same title, its nights from its first to Sunday, tonight's time and the reason, with OK only. From its draw until noon after its first night, while nothing is locked. OK is kept in `dismissedCards`, as every card's is (no schema change); a new start away from the person's own clears it. Monday's card answers it too when it already said the start. A start at the person's own time isn't announced.
- **The heads-up says a moved lock.** On a night whose lock starts at a different number of minutes before sleep than the night before, by the weekly rule, the week's start or the person, its body adds "· 75 min before sleep, was 30". Only that clause is added, so the heads-up's other changes (#226) merge around it. It's the one notice that reaches a person who doesn't open Dusk; without it on, the change is said only in the app. No other notification is added (D68).
- **Settings › Sleep has a row for the week,** under the buffers: the same title, the week's nights, what changed it this week, and the change still to come if the weeks go well: "Can grow to 60 min from Mon 21 Dec, if this week is calm" (or "after 2 calm weeks", after an ease or Screen Time's freeze), worked out by Monday's own rule. It shows only when there is something to say. So Monday's change has a home after Tuesday noon.
- **Keep fixes the buffer.** "Keep 30 every night" (was "Keep 30") puts last week's number back as a fixed buffer, so a calm week doesn't grow it straight back to the number just refused. "Grows with you" in Settings › Sleep turns growing back on. "Keep last week's" fixes each side that grew.
- **Growing stops at 60, whatever the target** (`gap.cap`, both sides; D76's line). D101 let a fitted target go one step past 60 on Health's sign, and #144's "Grows to" went to 90, so the weekly rule could lock a person 75 or 90 min before sleep without their choosing a number. Now:
  - the weekly rule never grows a buffer past 60, even with a stored target past it;
  - "Grows to" offers 0 to 60 in onboarding, flow #1 and Settings (`Limits.growsUpTo`); 75 and 90 are Fixed, chosen by hand;
  - a fitted target past 60 is offered at 60. `BufferSuggestion` and its Python reference are unchanged, so the parity cases hold; the raise is simply not offered. D101's assumed "raise past 60" is withdrawn in the app;
  - someone who fixed a buffer past 60 by hand and answers flow #1 keeps it, fixed.
  - Personal timing's −30 on a buffer of 60 still makes a lock 90 min before sleep (D107): that is the offer's "never more than 90 min before sleep", chosen with personal timing, and the week's card now says it.
- **Personal timing needs Health's sleep.** It is offered (flow #2) and a week's start drawn only with Health's sleep on at least 5 of the last 14 nights (`timing.minSleepNights`, `sleepLookbackDays`). The model needs 5 nights to tell how much a person's nights vary (D113), and two weeks covers the first week the offer waits for, with room for nights a watch was charging. Before, choosing Health was enough, and iOS doesn't say whether reading was refused, so a person with no watch, or who refused, was offered it and their lock moved for nothing. Settings › Sleep's row says "Needs sleep in Apple Health on 5 of the last 14 nights. A watch adds it." with no switch. Someone already on keeps the switch; their lock stays at their own time on weeks without the nights.
- **The offer says it's slow.** The card adds "It's slow, and may find nothing."; the sheet adds a row, "It's slow, and may find nothing" · "Nothing shows before 28 nights of sleep from Apple Health" (`timing.insightAfterNights`, the artifact's `min_nights`; a test keeps them equal); Settings' line adds the same sentence. The title "Learn what helps your sleep" and the insight's sentence are unchanged.
- **Apple Health is named under its figures:** last night's open card when it leads with Health's sleep, and Your sleep's measures when they come from Health: "From Apple Health, on this phone".
- **Layers.** `WeekLock` (TollCore) builds the words for both cards and the row; `GapRules.keep`, `Gap.judge`, `TimingRules.ask`/`hasSleep`, `HeadsUp.moved` and `Flows.timing` hold the rules, tested in `WeekLockTests` and `GrowthCapTests`. `Flows.due` and `TimingSetting` take the night log.
- **Assumed, for the founders:**
  - Keep fixes the buffer (rather than holding growth for two calm weeks, as after an ease).
  - The raise past 60 is withdrawn rather than confirmed; the app's listing already says up to 60.
  - The week's start is drawn from Monday noon, not Monday morning.
  - 5 Health nights in 14.
- **Not done:** Tonight's band is also being reworked by the founder-approved standard (#220), so the new card uses the band's existing night kind and slot only. Real notice for a person who neither opens Dusk nor has the heads-up on would need another notification, which D68 rules out.
- **Docs:** `docs/flows/before-bed.md`, `once-personal-timing.md`, `tonight.md`, `settings.md`, `heads-up.md` and `your-sleep.md`; device rows 361 to 366.

**D136. Pauses per block: each block its own supply, count, wait and length, and a pause lifts only its block** (2026-12-09, #237, founder, 9 Dec; amends D55's and D67's one pool, D67's "every block's shield lifts", D70's capsule rule, D73's line and spec §4's D-5 to D-7). From the app review: a pause under Study spent one of the night's, lifted the night's shield too if it ran into the lock, and a day block's pause inside the night's hours counted against the night's buffer week, which could move when the night locks.
- **Each block has its own pauses** (`Block.Pauses`: `weekly`, `waitSeconds`, `minutes`). Every block starts with what the pool had: 3 a week, a 60-second wait, 10 minutes. The week is the same for every block: each comes back to its own count at noon on Monday, none carried over (D67). Spent counts live in `DuskState.supplies`, by block id; a deleted block's goes with it.
  - **The night:** only its count is the person's, 0 to 7, "None" being 0, in its block editor's Pauses section. Its wait and length stay the config's.
  - **Other blocks:** the count, the wait (30 s, 1, 2 or 5 min) and the length (5, 10, 15 or 30 min), from `TollConfig` (`unlocks.weekly`, `door.waitChoices`, `door.minuteChoices`). Saving fits whatever comes in to these (`Pauses.fitted`), so a stray number can't reach the engine.
  - **Nothing in onboarding.** Ready still says 3 a week, the night's default.
  - **Edits wait for the block's end (B-3),** loosening and tightening alike, as every edit to a block that's on does. The ticket asked that loosening wait; holding both keeps one rule.
- **A pause lifts only its block.** Each block's shield is its own ManagedSettings store, `block.0` to `block.7`, by its place in the state's `blocks`; iOS shields what any store shields, so an app another block that's on holds stays blocked. Named by place, not by id: every apply writes all eight, so a deleted block leaves nothing behind and a wake that can't read the state can still clear them all (D130's lift is all or nothing, as before). The adapter, the monitor and ShieldAction share `ShieldAdapter`; the monitor gains no link.
- **One pause at a time, across every block (D-7),** so one DeviceActivity `door` interval still serves every block (8 × 2 + 2 stays under 20). Its interval is the pause's minutes plus `door.backupMinutes` (5), at least 15, so a 30-minute pause still has an end behind its warning. While Study's pause is under way the night's Pause is hidden, and the reverse; the night's own pause waits at most Study's minutes.
- **A pause ends when its own block ends,** not when every block has. `Door` carries its block, wait and minutes.
- **The night's buffers count only the night's pauses (D76).** A day block's pause, even inside the night's hours, never counts toward the buffer week. The transition log's lines carry the pause's block (`doorBlock`), so last night's bar, the night record's pauses and waits, and the week's kept pauses count only the night's; a line from before has none and counts as the night's, which it was charged to.
- **The block screen** names the shown block's own count: "This app is locked during Study. 2 of 3 pauses left this week." (D137's word) A block that allows none says "No pauses for this block." and has no second button, as at 0 left. Which block it shows is the one whose shield is up: of the active blocks naming the app or website (by its token, or by its category), not paused, the night first (`DuskState.shownBlock`), so ShieldAction's "Use a pause" asks for that block (`doorAskedFor`).
- **The pause sheet pauses one block** (`PauseChoice`): the one asked for, from the block screen's app or the line on Tonight, else the night, else the first on that allows pauses. "Pause Study for 10 minutes?", and for the night D137's "Pause the lock for 10 minutes?"; its dots, wait and minutes are that block's. With more than one block on that allows pauses, chips (Night, Study) change which; the sheet is 530 pt tall then, in every state, so it still never moves. Open, it says "Apps locked during Study are open until then. Other blocks stay on.", the last only while another block is on (`PauseChoice.othersStay`; never for a pause from before, which lifts them all). How it works says the night's own count. With no block on that allows any, it says so ("No pauses").
- **Tonight.** The night's state keeps its dots and Pause, now the night's own, and shows neither when the night allows none. A day block's line stays one line with its own count and Pause: "Study on until 5:00 pm · ●●○ · Pause", spoken "2 of 3 pauses left for Study"; at 0 Pause is absent, not dimmed (the founder rejected a dimmed one). While its pause is open the line reads "Study paused until 11:10 am", led by the pause glyph, with Lock again in Pause's place, and the night's state stays as it was (the Tonight standard's case D, on the line, since moving Pause into the state's row was rejected). Two or more day blocks on keep "2 blocks on until …" with one Pause, and the sheet's chips pick. It hangs in the state's row under the words (D137), so its Pause coming and going never moves the time. At the largest sizes the words stack over the dots and the capsule.
- **Schema 9** (`Migration.v8to9`): every block gets the pauses it had, and the shared pool becomes the night's, spent count and week included, so the night has exactly what it had left; other blocks start this week with none spent. A pause under way at the upgrade keeps no block: it lifts every block until its time, as it was started to, is charged to the night, and Lock again gives it back there. The store every block shared, `sleep`, is cleared at every apply after the blocks' own are set, so no shield stays in it and nothing is unblocked in between. `minReader` stays 4 until a block's pauses differ from the defaults, held edits included; then it's 9, since an older build would give every block three again and offer pauses on a night set to none. Fixture `v9.json`.
  - **A downgrade** with the defaults refills every block's pauses: the older build reads no `supplies` and starts the shared three. It never clears the blocks' own stores (`block.0` to `block.7`), so a downgrade while a block is on leaves those apps locked after the block ends, until this build is back or Dusk is deleted. TestFlight only: downgrade with nothing on, otherwise delete and reinstall (device row 385).
- **Tested** (`PausesPerBlockTests`, `PauseUpgradeTests`, `DoorTests`, `StateFixtureTests`, `QuietBlocksTests`): overlapping blocks where only one is paused (each way, an app in both, the paused block's end, Lock again's return, one at a time), the block asked for, none allowed, a day block's own wait, length and count, the night's fixed wait and length, fitting on save, an edit held through the block, a day block's pause in the buffer before sleep, the night's record and bar, and the block screen's choice of block. D130's reliability tests pass unchanged.
- **Assumed, for the founders:**
  - The night's editable setting is the weekly count only; its wait and length stay 60 s and 10 minutes. Day blocks set all three.
  - Ranges: 0 to 7 a week; waits of 30 s, 1, 2 or 5 min; lengths of 5, 10, 15 or 30 min.
  - One pause at a time across every block, kept from D-7, so one DeviceActivity interval serves them all.
  - Every edit to a block that's on waits for its end, tightening included.
  - With two day blocks on, one line and one Pause, and the sheet's chips pick.
- **Not done:** nothing in onboarding, as asked. The lift after a night's end that can't read the state stays all or nothing: which store is which block's isn't readable without the state.
- **Docs:** `docs/flows/pause.md`, `blocks.md`, `tonight.md`, `data.md`; spec §4's D-5 to D-7 and §10; architecture's model, shield, door and scheduling; `docs/app-store.md` (the description's pause line and the review notes); `docs/renders.md` (`home-day-paused`, `door-study`, `door-choose`, `door-no-pauses`); device rows 371 to 385. The website's support page says the same in its own repo.

**D137. Tonight's standard: the time stays put, the pill every free night, "Not now" is final, confirmations fade, and "locked" is the state's one word** (2026-12-09, #238, the founder's decisions on the Tonight standard (#220); amends D33's pill, D86 (now the time doesn't move with the state's own row either), D92's three "Not now"s, #160's and D123's answer cards with their OK, and spec §7's words).
- **The big time never moves with what hangs under it.** `HomeLayout` used to place the whole state (words, dots, capsules, another block's line) a third of the way down the free room, so a capsule coming lifted the time by a third of its height: in the renders the time's frame was at 242 pt locked, 225 pt with Before sleep or Start dawn, 209 pt with both, and 231 pt instead of 251 pt with Study's line. Now the state is placed by its words alone (glyph, eyebrow, time and its lines), as if nothing hung under them, and the row hangs under the words (`HomeRole.row`; `HomeHero` draws either part). The band and the strip keep clear of both, as before. At accessibility sizes the words start a fixed 20 pt under the bar (they used to float on a spacer). The time still moves when the state itself changes (another eyebrow, another line), which is the state changing.
- **The pill shows every free night** (until bought; none only with no night). While the price may show (`Selling`, D133: nothing locked, not in the night's hours) it's the button it was, with its chevron, opening the purchase sheet. While anything is locked, Study included, or in the night's hours, away included, it's the same capsule as a plain label: no chevron, no press, no hint, nothing opens. So nothing is sold at night (D33), and a free night never hides behind a day block.
- **"Not now" on every offer is final.** The setup offers and Before bed's card already were; the one-time flows came back daily until the third "Not now". Now `flows.offers` is 1: the first "Not now" applies the flow's defaults (which change nothing) and it never returns. Rule 4 of the proposal (asks coming back three times) was rejected. Each offer's home in Settings, checked:
  - Only when I'm home? → Settings' Only when I'm home row;
  - A heads-up before your night? → Settings' Heads-up;
  - Lock apps 15 min before bed? (installs from before D76) → Settings › Sleep, the buffer before sleep;
  - Something for the next N minutes? (Before bed's card) → the Before sleep capsule each gap, and Settings › Sleep's helpers switch;
  - Wake to light? → Settings › Dawn;
  - Fit Dusk to your sleep → Settings › Sleep (hours and both buffers);
  - Learn what helps your sleep → Settings › Sleep's personal timing switch.
  Monday's card and the week's start card aren't offers: their answer is "OK" and they're about one week.
- **The note after "Not now".** "You can find it in Settings later." takes the card's place at once (`TonightBand.Item.notNowNote`, after problems and before everything else, so it shows in the gap after Before bed's card too), with the gear glyph, in `label2`, without a card's surface. It's held in memory (`AppModel.notNowNote`), like the answers: no stored state changes.
- **Which cards fade and which stay** (`TonightBand.Item.fades`, tested):
  - **Fade on their own:** "Heads-up on" (with its time), "Dawn is on · Tap Start dawn at night.", and the note after "Not now". They have no button: OK is gone.
  - **Stay until fixed:** Screen Time off, a build that can't save, the night without its apps, a night that didn't lock, apps that can't be read back, location short of Always, and "Notifications are off for Dusk" (the heads-up refused; Open Settings or Turn off).
  - **Stay until answered:** the offers and the one-time flows; Before bed's card; Monday's card and the week's start card (OK, or Keep).
  - **Last night's row** keeps its own rule: until noon or OK.
- **How a card fades.** It arrives with the band's 200 ms fade, is spoken to VoiceOver as it arrives (an announcement with its words), and after `band.fadeSeconds` (6 s, a new tunable in spec §10) leaves with the same 200 ms fade in place; design §2.5 has the row. While VoiceOver runs it doesn't leave on a timer, since it could go before it's heard: it stays until the person leaves Tonight (another tab, Settings, a push) or the app goes to the background, which clears it either way. A demo render keeps it.
- **"locked" for the state, everywhere people see it.** "Block" stays the noun for a block (spec §3, D27): a block locks apps. Changed: the block screen ("Locked until 7:15 am", "Locked", "This app is locked for the night.", "This app is locked during Study.", "This site is locked …"); the pause sheet ("Pause the lock for 10 minutes?", "Locked apps open for 10 minutes when the wait ends.", "Locks again at …", "The locked apps are open until then.", "Everything you didn't lock still works."); Tonight ("Nothing locks tonight", "Screen Time is off for Dusk. Nothing can be locked.", VoiceOver's "Nothing locked", "Pause the lock", "locked", "away, nothing locked"); Settings' How it works and Blocks ("A pause opens locked apps …", "Apps to lock", "its apps stay locked", "stop being locked"); setup ("To lock apps at night", "can't lock anything", "A locked app says when it opens …", "Nothing is locked until the purchase"); the purchase sheet's footnote. Spec §7 says the same now; `CopyTermsTests` bans "blocked" and "blocking" from every string in `Copy`. Outside the app: `docs/app-store.md`'s description and review notes, `docs/privacy.md`'s three lines (dated 9 December), and the website's copy (its own repo). The App Store keywords keep "app blocker" and "block apps": they're what people search for, not the app's words.
- **Not here.** Everything about pauses (their count, Pause at 0 left, Pause on another block's line, Lock again under another block) is #237's. The proposal's B and C were rejected.
- **For the founders:**
  - the confirmations lost their OK, since they now go on their own; with VoiceOver they wait for the person to leave Tonight;
  - 6 seconds is a guess for "a few seconds": device rows 389 and 391 check it reads in time;
  - at accessibility sizes Tonight's state now starts just under the bar instead of a little further down.
- **Renders:** `home-not-now` (new), and Tonight's states before and after in the PR. Device rows 386 to 395. Docs: `docs/flows/tonight.md`, `heads-up.md`, `dawn.md`, `set-home.md`, `before-bed.md`, `once-fit-sleep.md`, `once-personal-timing.md`, `purchase.md`, `pause.md`, `onboarding.md`, `permissions.md`, `blocks.md` and the flows README; design §2.5; spec §7 and §10.

**D138. The insight in weeks compared, with its range; nights that didn't go to plan told apart; helpers for someone lying awake** (2026-12-09, #239, founder decisions of 9 Dec, from the app review; amends D69's dots, D118's sentence and headline, and D134's "not on Tonight").
- **The insight's sentence** (founder). "In weeks when apps locked 30 min earlier, you fell asleep 5 to 19 min sooner." The range is the model's 90% range (D118), now inside the sentence; there is no point estimate on screen. The later case reads the same way: "…, you fell asleep 3 to 14 min later." Ends that round alike read as one number.
  - **Why not "because".** The start is randomized a week at a time (D66, D99), so at the 28-night minimum (D113) the finding rests on four or five weeks, and any one of them can hold an exam, a trip or an illness. "In weeks when" says what was compared and stays true if one week was unusual. No sentence in the app says "because" now; the test that allowed only the insight's now allows none.
  - **The card's hierarchy** (`FindingCard`): personal timing's tile, then three tiers. The headline is the way, "Asleep sooner" or "Asleep later", at the measures' stat size with Asleep by's glyph (never colour alone), and no number, so no one figure stands in for the range. The sentence with the range sits under it at body size, in full colour. Last, quiet, with Health's glyph: "From 34 nights of sleep in Apple Health", which names the measure where it fits.
  - **Nothing found.** Under 28 usable nights the footnote says "Dusk is still learning what helps your sleep, from 12 nights of sleep in Apple Health so far. Anything it finds shows here." From 28 on (`timing.insightAfterNights`), "still learning" would hide that the model has had enough nights and seen nothing clear, so it says "Nothing clear yet from 34 nights of sleep in Apple Health. Dusk keeps comparing, and anything it finds shows here." It promises nothing either way.
  - **Unchanged:** Tonight's "30 min earlier this week, from what Dusk found" (it names where the finding is, not its minutes), the title "What Dusk found", and the model.
- **Nights that didn't go to plan stay on the dots, told apart** (founder). On Your sleep's week and last night's "Last 7 nights" (`NightDots`, `NightMarks`):
  - **Didn't lock:** a night that was due and didn't run is a hollow dot with `lock.slash` (was a plain hollow dot, D69), so it reads apart from a night away, after the trial or with Screen Time off, which keep their glyphs. VoiceOver: "Wed, didn't lock" (was "not locked", which can read as a setting the person chose).
  - **Locked, no sleep in Apple Health:** for someone who chose Health, a night the lock ran with no sleep from Health is still a filled dot (it ran, and it's a star), with `heart.slash` cut out of it in `onAccent`. VoiceOver: "Fri, locked, no sleep in Apple Health". Only when Health has sleep for another of the nights shown: with none at all (no watch, or reading refused, which iOS doesn't tell apart), seven marked dots would only repeat what the measures already say. Health's sleep comes as a correction on a later opening (D92), so a night marked this morning loses its mark once a watch's sleep arrives.
  - **In words, once:** under the dots, one line for each of the two marks present: "Apps didn't lock." and "No sleep in Apple Health. It may not have been recorded." The second says both things it can mean (a watch off or charging, a late sync, or no sleep), and neither line asks why or names a cause. Read by VoiceOver too, since the dot's own words can't say "not recorded". The pauses' week (no pauses left) and the free nights show the didn't-lock mark, without Health's mark or the lines: the pause sheet's height is fixed, and the free nights are frozen facts (D82).
  - **Checked against D69's style:** the hollow outline stays for every night that didn't lock, now always with a glyph; the filled dot stays for every night that did. No dash, no "missed", no count of what didn't happen. The "A new week" row of dashed dots is unchanged.
- **Helpers after bed** (founder). From bed until wake, while the night is locked, not paused, with the helpers on (`HomeSnapshot.helpersInBed`), Tonight's quiet before-bed capsule stays in its place with its glyph and asks "Lying awake?". It opens the same sheet, led by Sleep help's advice (D134) in full colour: "If it's been a while, get up and do something quiet in dim light. Go back to bed when you feel sleepy." then "Or pick one here. Each ends with the phone down." and the three helpers, at 610 pt so the choices fit at the default size.
  - **Where.** Chosen over the block screen's sheet: the pause sheet a blocked app leads to is about the pause and has fixed heights (one job per screen), and iOS's block screen can't hold another button. On Tonight it sits under the pauses, never above the time, and swapping its words at bed moves nothing. The change to Tonight is the capsule's words and one snapshot field, so another branch's layout work (#238) isn't touched.
  - **Never opens an app.** A helper is a log line and, for the tone, audio: the shield, the pauses and the night stay as they are (tested for each helper at 2:40 am).
  - **The record keeps its meaning.** The night record's private `helper` (D80, D85) is the last helper opened before bed; one opened after bed is in the transition log only, so the field the sleep model's data reads is unchanged (`NightFacts`, tested).
  - **Not after wake.** The buffer after waking isn't the night any more, and during a pause the phone is already in hand.
- **Layers.** Rules in TollCore: `NightMarks.swift` (`Dot`, `Mark`, `Key`, `markingSleep`), `HelpersInBed.swift`, `YourSleep.Finding`, `Copy.Timing`, `Copy.Helpers`, `Copy.YourSleep`; tested in `NightMarksTests`, `HelpersInBedTests`, `TimingInsightTests`. No stored state changes: no schema, migration or fixture.
- **Symbols:** `lock.slash` (a night that didn't lock) and `heart.slash` (no sleep in Apple Health), design §2.6.
- **Assumed, for the founders:**
  - The headline is the way with no number ("Asleep sooner"), rather than the sentence alone.
  - "Nothing clear yet" from 28 nights on, rather than "still learning" for ever.
  - A night without Health's sleep is marked only when Health has sleep for another of the nights shown.
  - The entry is Tonight's capsule, worded "Lying awake?", and it follows the helpers' switch in Settings › Sleep.
- **Docs:** `docs/flows/your-sleep.md`, `before-bed.md`, `tonight.md`; design §2.6 and the counts line; `docs/app-store.md` (the helpers' bullet); `docs/renders.md` (`sleep-nights-marked`, `home-morning-marked`, `home-awake`); device rows 396 to 400.

**D139. An accessibility pass: AX5 on the iPhone SE, pauses announced, time rows by their title, Dawn's words kept for VoiceOver, 44 pt targets, and contrast measured** (2026-12-09, #245, from the app review; amends D89's faint names and design §2.3's and §4's numbers).
- **AX5 on the smallest screen.** Every demo scenario that changed since 4 Dec was rendered at AX5 on the iPhone SE (`ax5`, device `iPhone SE (3rd generation)`), in four runs of about 30, then again after the fixes with D140's new screens (`block-night-apps`, `settings-stays-open`, `before-bed-breathe-silent`), at AX5 and the default size. What was cut or broke badly, and its fix:
  - Tonight's line under the time ("30 min before sleep", or the week's held start) cut to "30 min before…" when the free nights' pill took room (`home-last-night`): it wraps now, as the line under it already did. The pauses' "2 of 3 left this week" beside the dots wraps too.
  - "starts in 2 h 5 / m" (the line D140 since made "apps open at …"): a number and its short unit could break apart, as they still could in last night's "Locked 8 h 30 m" and the measures. Every short duration (`Copy.Home.duration`, `Copy.length`, `Copy.Insights.hours`) joins them with a no-break space (`Copy.unit`, tested), so "5 m" moves to the next line whole.
  - The free nights' pill broke "Night 5 of / 7 free" beside its segments: at accessibility sizes the segments sit over the words.
  - Welcome at accessibility sizes pinned its main button and both links, which on the SE left one word of the promise in view above them. Only the main button is pinned now, as `PinnedBar` already does for the block editor; the links end the scrolling page.
  - The block editor's rows (Name, Apps to lock, Place) were given less than their height inside the card, so at AX5 on the SE their words spilled over the title, the kinds and the rows around them. Every row of a `Card`, and every `CardRow`, now takes its whole height.
  - The apps screen's count line ("This block: 0 apps and sites" beside "All blocks: 7 of 40") broke a word per line beside each other; the two go one under the other when they don't fit.
  - Seen and left: sheets at accessibility sizes scroll their words behind pinned buttons, with little in view on the SE (`SheetPage`, as designed); Tonight scrolls under the tab bar (D111); Apple's steppers in the pauses and the breath's length are 32 pt tall (Apple's control, design §2.4); the Turn on link beside Screen Time's Off in Settings wraps to two lines.
- **Pauses are announced.** VoiceOver heard nothing as a pause's wait began or as the apps opened, only the 30-second steps between. Now `PauseAnnouncement` (TollCore, tested) gives "Wait started. Opens in 1 minute." when the wait starts, and "Paused. Locked apps are open until 11:51 pm." when it opens ("Study paused. Apps locked during Study are open until …" for a day block, D136). Posted from `LiveHome` on a change of the pause's phase, so it's said with the sheet swiped away too. Cancel, Lock again and the pause's end say nothing of their own: the screen after them does. `AccessibilityNotification.Announcement` is still the API on iOS 26.
- **Time rows read as their title.** Apple's compact time picker read as "Time Picker", with the row's title said twice on the group around it, and was 36 pt tall. Fall asleep and Wake up (onboarding, the Fit flow, Settings › Sleep) are now a 44 pt capsule with the time, labelled with the title and the time as its value, that opens Apple's wheel in a popover beside it, as the block editor's hours already did. The wheel is still Apple's (design §2.4).
- **Dawn's tapped words stay while VoiceOver runs.** They went after 10 seconds whatever; someone using VoiceOver may not have reached them. With VoiceOver on they stay until it's off, then go after the rest of their 10 s. See it (Settings › Dawn) is a preview the person starts, and keeps its 15 s.
- **Touch targets.** Appearance's segments keep the board's 32 pt track and answer a 44 pt touch. The block editor's day chips answer over their whole share of the row, gaps included: 44 pt or more each way on a 375 pt phone, with the chips drawn as before. The renders also read Tonight's card actions ("Turn on", "Not now") as 17 pt: their 44 pt frame was around the button, which makes room but not touch. It's inside the label now, there, on last night's OK, on Settings' buy link and on every link to iOS Settings (`SettingsLink`, 18 pt before), which keeps the room it took.
- **Contrast, computed** (design §2.3 has the table):
  - Light `label2` `#4F5258` → `#3E4146`: secondary text, often small, was 6.1:1 on cards and 5.4:1 on tiles; now 8.0:1 and 7.1:1 (Increase Contrast `#2E3034`, 10.3:1). It stays clearly lighter than `label` (13.3:1). Every screen uses it, so all four runs above are of the new value.
  - Light `ok` `#256B4D` → `#1F5C42`: it was 4.4:1 on a tile, under 4.5; now 5.4:1, and 6.1:1 on cards. `ok` and `warn` gain Increase Contrast values, as every other text token has.
  - Your sky's default names were `line`, 1.2 to 3.7:1 behind the names as placed, and D89 allowed it as decoration. They are words, so each light now has its own name colour, the faintest that keeps placed names 4.5:1 or more, measured behind every name in wordless renders from 5 to 180 nights, the poster included (the brightest tenth of the sky around each name): night `#A2A8B2` (6.0:1 at the worst), evening `#D0D3D9` (5.0:1), morning `#EEECE6`, the sky's text, since the morning's glow is the brightest (5.2:1 or more, except 4.4:1 at the brightest point measured, low over the horizon around Orion). Lines stay `line`, faint; a tap still brings them forward. In the morning a tap no longer brightens the names, which are already the sky's text.
- **Bold Text and Reduce Transparency** have device rows now (406, 407): `tollType` uses system fonts, which iOS emboldens, and no content is a material; the tab bar is Apple's glass.
- **Not changed:** the hero time's AX2 cap, the countdown's AX2 cap and Appearance's xxxLarge cap stay (design §4); Tonight at AX5 scrolls under the tab bar as D111 allows.
- **For the founders:** the morning sky's names are now as bright before a tap as after it, and the night's and evening's are brighter than D89's faint grey. That trades some of the sky's quiet for names people can read.
- **Layers.** Rules in TollCore: `PauseAnnouncement.swift`, `Copy.Door.waitStartedSpoken`/`openedSpoken`, `Copy.unit`; tested in `PauseAnnouncementTests` and `UnitsStayWithTheirNumbersTests`. Views: `RootView.LiveHome`, `DawnView`, `TimeRow`, `AppearancePicker`, `DayChips`, `TonightCardView`, `LastNightBand`, `HomeHero`, `PillView`, `WelcomeView`, `BlockAppsView`; TollUI's `Card`, `CardRow` and `SettingsLink`. Tokens: `TollColor`, `SkyColor.Palette.name`. No stored state changes: no schema, migration or fixture.
- **Docs:** design §2.3 (the contrast table, `label2`, `ok`, `warn`, the sky's names) and §4; `docs/flows/pause.md`, `dawn.md`; device rows 401 to 410.

**D140. Always open inside a category, what stays open at night, one way to write a time, the evening's line in words, daytime sleep as one night, and breathing without sound** (2026-12-09, #246, from the app review; amends D44's short times on Blocks, D80's "no visual pacer: the tone does the pacing" with a felt one, D93's "until noon" for a night that ends after it, and design §2.5's haptics).
- **Always open inside a category.** A block that locks a whole category (Social) locked every app in it, so someone couldn't keep a messaging, ride or medical app in it open. Now the block's apps screen has an **Always open** section while a category is chosen: a second `FamilyActivityPicker`, iOS's own rows, and "1 of 10".
  - **The shield.** Each block's store (D136) shields its categories with `.specific(categories, except:)`, the kept apps as the applications' exceptions and the kept sites as the web domains'. Only in the block's own store: an app another block locks by name or by its category stays locked there, since iOS shields what any store shields. `ShieldPlan.keptOpen` sits beside `stores`, filled only while a block that keeps apps shields; the store mapping and every D130 and D136 test are unchanged.
  - **The block screen** doesn't count a block that keeps the app open (`Blocklist.blocks`), so the one it names is the one whose shield is up. Its "Use a pause" reaches ShieldAction with a category-shielded app's category alone, never the app, so there a block that keeps nothing open comes first (`Block.holdingCategory`): with the night keeping WhatsApp open in Social and Study locking Social, the button asks for Study, as the screen said.
  - **One app is never both** locked by name and kept open in one block: saving drops the block's own apps from its kept ones.
  - **Counted apart** from the 40 across every block: they're exceptions, not shielded by name. At most `blocks.maxKeptOpen` (10) a block, refused by the engine (`tooManyKeptOpen`) and said where it's chosen. Kept apps go when the last category does.
  - **The warning beside D133's:** "Need one app from a category? Keep it open under Always open." on every block's apps screen with a category, under the night's own line. Setup's apps step says it can be done later on Blocks; setup itself has no second picker, to keep the step short.
  - **Schema 10** (`Block.keptOpen`, `keptOpenCount`; `Migration.v9to10` adds nothing). `minReader` stays until a block keeps an app open, then it's 10: an older build would lock that app with its category. Fixture `v10.json`.
- **Settings › What stays open at night** (Help, first row): a sheet saying phone calls, alarms and Emergency SOS work at any hour, apps and sites not chosen stay open, and each block's kept apps under its name, in iOS's own rows; with none, how to keep one. Its row: "Calls, alarms and apps you didn't choose", or "… and 2 apps you keep open". Rules in `StaysOpen`. Calls, alarms and SOS rest on decisions §5's finding 1, still a device check (row 417).
- **Settings' permission rows say what they're for**, in setup's words: Screen Time "To lock apps at night", Location "So your night starts when you're home". **Apple Health gets a row** under Location, "Sleep only, read and never written", On or Off as chosen; it only reports, since iOS never says whether reading was allowed (D133) and Health's own app is where it's changed.
- **Defaults are marked:** "Dark is the default" under Appearance (its picker is too tight for a mark), and "Default: 30 min, growing to 60" (15 to 30 after waking) under "Grows with you" in each buffer's sheet.
- **A time is written one way.** Blocks' rows, their next start ("Wed 9:00 am"), the strip's snippet, Settings › Sleep's row and the editor's switch line dropped ":00" from whole hours (D44); Tonight and the block screen didn't, so 5 pm read two ways. Now every sentence and row reads "5:00 pm". Only the strip's hour marks, the night picture's and the charts' axes keep "5 pm": they're labels on a scale. `Copy.span` lost its `short`.
- **The evening says when apps open, in words.** Under "Apps lock at 10:15 pm" the line was "At home · starts in 3 h", which said less than the time above it, and with home set but the phone away it read only "Starts in 3 h". Now "At home · apps open at 7:15 am", "Once you're home · apps open at 7:15 am" (the night waits for home) or "Anywhere · apps open at 7:15 am": the lock's end, the buffer after waking included. One line, as before, so the time doesn't move (D137).
- **Arriving home can take a few minutes.** iOS notices an arrival within 3 to 5 minutes on average (decisions §5, finding 3). The home map says once, under its privacy line: "Arriving home can take a few minutes to register."
- **Daytime sleep is one night.** Blocking already worked for a window that doesn't cross midnight, but nights are keyed noon to noon, so a lock from 8:00 to 16:00 was cut at noon: its afternoon counted as the next night in last night's card, the night record and the buffers' week, and last night's row never showed (it stayed until noon).
  - **The key** (`NightKeys`): a night still keys by the day its sleep starts, noon to noon. A lock that holds noon, at its end (sleep in the day) or at its start (bed 12:30 with an hour before it, so the lock starts at 11:30), keeps every log line from its start to its end, and the sweep's wakes after it (`sweep.reach`), with its night; everything else keys as before. A night that doesn't hold noon keys exactly as it did (tested hour by hour). The night records, last night's bar and its locked minutes, the missed-night note, and This week's and the free nights' dots read it; the keys are built from a night before the first one asked for, so at 1 am the night before last's afternoon stays its own. The buffers' tally keys by bed, as the record does.
  - **Last night's row** stays until noon, or for a night that ended after noon, `band.lastNightHours` (5) after its end, as a 7 am wake keeps it until noon.
  - **Health's sleep:** a sample that starts inside the planned sleep keys with that night, and isn't taken for a nap because of its hour (`SleepNight.from(sleep:)`, used for the nightly corrections).
  - **The sleep model:** a record's `night` is the same key as before and its fields mean the same; only a daytime night's lines are no longer split, so the model's reader is unchanged (`uv run pytest` passes).
  - **Not changed:** the week still turns at Monday noon (D70), which for a day sleeper falls inside the night. Setup's estimate from Health still reads 6 pm to 2 pm, so someone who sleeps in the day sets their hours by hand.
  - **A limit, named:** a key holds one night. Hours that mix day and night sleep, such as weekdays 08:00 to 16:00 and weekends 23:00 to 07:00, put Sunday's 23:00 and Monday's 08:00 in one noon-to-noon day, so Monday's sleep has no night of its own (no record, no dot), and the free nights' keys name Sunday twice. Giving a day two nights changes every record's key, so it waits for the founders; the hours editor allows it today.
- **Breathing without sound.** The breathing page's link, "Without sound", swaps the tone for a slow swell felt in the hand through each in-breath and nothing through each out-breath, the same breath and minutes (`Breath.swells`, `TollData`'s `BreathFeel` on Core Haptics); "Use the tone" swaps back. The choice is kept (`Helpers.silent`, schema 10), so the next time starts without sound, and the choice's line reads "Felt, not heard, with Dusk open".
  - **Why felt, and with Dusk open.** iOS plays haptics only while the app is in front, so the page says "Keep Dusk open and rest the phone face down on you." and the screen stays awake while it runs; it ends if Dusk leaves the screen. A dim pulse on screen was the other way; design §2.5 bans pulsing and looping, and a face-down phone shows nothing anyway.
  - **Its strength:** `helpers.swellIntensity` 0.5 and `swellSharpness` 0.1, soft and low; the last swells fade with the tone's own fade. A phone without haptics keeps the tone and has no link.
  - **Design §2.5** has its row, and the haptics line names it as the one haptic outside TollUI's three.
- **Layers.** Rules in TollCore: `NightKeys`, `StaysOpen`, `Breath.swells`, `Block.keepsOpen`, the engine's `keptOpen`, `TonightBand.reviewUntil`, `Copy`. Adapters: `ShieldAdapter` and `Blocklist` (Screen Time), `BreathFeel` and `SleepSource` (TollData). Tested in `KeptOpenTests`, `DaytimeSleepTests`, `EveningLineTests`, `BreathWithoutSoundTests`, `StateFixtureTests` (v10) and the updated time and evening expectations. The fixture test now orders its files by number, since "v10" sorts before "v2" as a string.
- **Assumed, for the founders:**
  - 10 kept-open apps a block; kept open is per block, not one list for every block.
  - No Always open in setup: Blocks has it, and setup's note says so.
  - The evening line gives the end, not the countdown, which the strip and the big time cover.
  - People who sleep in the day are in scope for the night's grouping and last night's row; the week's turn and setup's Health estimate stay night-shaped (above).
  - Breathing without sound is a haptic with Dusk open, not a visual pacer.
- **Not done:** hiding Health's sleep figures inside the app, and renaming the clever labels ("Try this in bed", "Keep your nights.", "Wake to light?") weren't in the ticket; both are for the founders.
- **Docs:** `docs/flows/blocks.md`, `settings.md`, `tonight.md`, `before-bed.md`, `set-home.md`, `data.md`; design §2.5 and §2.6; spec §7's Settings and §10; architecture's shield and data; `docs/renders.md` (`block-night-apps`, `settings-stays-open`, `before-bed-breathe-silent`); device rows 411 to 425.

**D143. History and stars survive deleting Dusk: Dusk's own record of each night in the Keychain** (2026-12-09, #250, founder, 9 Dec: deleting and reinstalling the app wiped Your sleep and the sky; follows D78 and D82; leaves D131's backups as they are). Deleting an app deletes its App Group, and with it the night log. iPhone backups don't help there, and the night log holds Health's sleep, which stays out of iCloud (guideline 5.1.3). The Keychain outlives deleting the app, and iCloud Keychain already carries the free nights' start to a new phone (D78), so the nights go there too, without Health.
- **The ledger.** One Keychain item a year, account `nights.<year>` under the trial start's service, written twice as the trial start is: this phone (`AfterFirstUnlockThisDeviceOnly`) and iCloud Keychain (`kSecAttrSynchronizable`, `AfterFirstUnlock`). No new entitlement or capability: the app's own access group, as since D82.
- **Gregorian days and years.** The ledger names a night by its Gregorian day and an item by its Gregorian year, whatever the phone's calendar (`NightLedger.key`, `year`). The night log's own `night` key follows the phone's calendar (`NightRecordLine.key`, a Japanese year reads 8); the two meet through the night's date. Otherwise a Japanese calendar would never write the ledger and a Buddhist one would look up some 1,000 items each opening.
- **Changed in place.** `Keychain.set` updates an item that's there (`SecItemUpdate`) and adds one only when it's missing. Deleting then adding, as before, would sync the deletion to every phone even if the add failed; the trial start gets the same.
- **What a night holds:** its date, whether the lock ran, when it started and ended, the minutes locked, the pauses, the reaches, the last reach and the latest 8 reach times (`ledger.tapsPerNight`). That's what the sky, a star's "Locked …" line, the reach chart and the trends that don't need Health read. Nothing from Apple Health, no place, no app, no planned hours.
- **Its format:** text, `dusk-nights 1 <year>`, then `MMDD ran start end locked pauses reaches last taps` a night, times in minutes from the night's noon. About 35 bytes a night, so about 13 KB for a year when every night runs; at most 32 KB a year, as only the reach times grow and they're capped (`NightLedgerTests.aYearStaysSmall`).
- **It only grows.** Every write is what the item held plus every night in the night log; a night already held is replaced only by a copy where the lock ran, or ran longer (two phones on one Apple ID). An item a build can't read (another format, a line out of shape), or one the Keychain didn't answer for, is never written over. New fields only go at a line's end and a reader keeps those it doesn't know (`docs/architecture.md`).
- **When.** The app writes it on opening and after setup's Done, after recording the nights (`NightLedgerStore.sync`); the extensions never touch it (no `TollData`). Writes happen only when a night is added or changed.
- **A new phone waits before making the iCloud copy.** A missing iCloud item is created only once this phone's own first night is `ledger.shareAfterDays` (2) days old (`NightLedger.mayShare`), so iCloud Keychain has time to bring the old phone's item, which a new phone's own item could otherwise replace when the two meet. The copy on this phone is made at once, and an item that's there always takes new nights. Device row 450.
- **Coming back.** At the same moments, the nights the night log lacks are appended to it as restored lines (`dusk.restored`), when they're from before the first night this phone recorded itself, or, with none yet, from before tonight. From then on a night is this phone's own to record, so another phone's copy of a date never takes its place. It isn't the day of setup: a phone restored from an iPhone backup or moved with Quick Start keeps its state, setup included, but starts the night log again (D131), and its nights must come back too; a night its own transition log still holds is recorded from that log first, and only earlier ones come back. A restored line holds the fields above and nothing else; Your sleep, the sky, the reach chart and the trends read it as any night. The rule is TollCore's `NightLedger`, tested in `NightLedgerTests`.
- **Health's sleep comes back from Health.** Once the person has chosen Apple Health (still chosen, after a backup restore), the nightly correction reads Health back to the earliest restored night still without sleep, once for each restore (`NightLedger.Restored.readBack`), not only the last 7 days; then the usual 7. How many restored nights were read back for is kept in `ledger-readback.txt` in the App Group, out of backups like the night log (`LedgerReadBack`), so a restored phone can't carry a count that stops its own read-back. Health's sleep reaches restored lines through the same correction (`rev`) as every night. While Health has nothing for them, the wide read is tried again at each opening; it finds no samples, so it's left as it is.
- **Not the models, nor this phone's firsts.** A restored line has no planned hours, so `SleepModel`'s reader can't decode it and skips it, and `datascience`'s `latest` now skips `dusk.restored` lines the same way, corrections included. Personal timing's learning and its insight start over after a reinstall, and its offer doesn't count restored nights' sleep (`TimingRules.hasSleep`), as the model learns from none of them. The first morning's ask for Health counts only this phone's own nights (`PastNight.restored`), so it still comes after the first own night. `Recovery` takes the newest line this phone recorded, never a restored one, and the buffer suggestion leaves restored nights out (their pauses by buffer are unknown).
- **Not this week's dots or the missed-night note.** Both read the transition log only (`Week`, `MissedNight`), never the night log, so a restored night shows in neither; it shows in the sky, the count, the trends and the reach chart.
- **The reach chart after a restore** keeps the latest 8 reach times a night: a night with more loses its earliest from the chart, though its count stays whole.
- **The monitor's window.** It checks only the night log's last 16 KB for nights already recorded (`NightKeeper.keepRecent`). Many restored lines appended after the newest own line can push last night out of that window, so the monitor writes it once more; every reader takes the first written of equals, so nothing changes.
- **What still resets on a reinstall:** blocks and their apps, places, Settings, Dawn, the buffers and their weeks, this week's dots before the day of setup, personal timing and what it learned, "Stars seen" (the newest star arrives once more), and nights recorded by the monitor that Dusk wasn't opened after before it was deleted. The free nights are unchanged: D78's start already outlives a reinstall.
- **Privacy:** `docs/privacy.md`'s "In your iCloud Keychain" says what's kept, its size, and that none of it is from Health; the label stays "Data Not Collected" (`docs/app-store.md`). The website's privacy page needs the same words (its own repo).
- **Assumed, for the founders:** iCloud Keychain, which the person controls, is acceptable for a history of when their phone was locked at night. There is no in-app way to erase the ledger; deleting Dusk keeps it by design. A "Forget my nights" in Settings would be its own ticket.
- **Docs:** `docs/flows/data.md`, `your-sleep.md`, `docs/architecture.md`, spec §10 (`ledger.*`); device rows 441 to 450.
