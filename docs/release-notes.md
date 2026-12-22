# Release notes

What changes in each version of Dusk, in the app's words (spec §8: facts, plain words, no praise, no exclamation marks). It is the source of two things, as `docs/privacy.md` is of the privacy page:
- the App Store's **What's New** text for each version, and
- the website's **What's new** page (`/changes/`), which repeats each App Store version's entry word for word.

**How to keep it.** A pull request that changes something a person can see adds a line under **Next** in the same PR, saying what changed for them, not how. When a version goes to the App Store, **Next** becomes that version's entry, with its number and date, and a new empty **Next** starts. TestFlight builds aren't listed one by one: their tags (`ios/scripts/next-version.sh`) and the decisions they cite are the record, summarised once below.

## Next

The first App Store release. Version and date: to be set when it is submitted.

Dusk locks the apps you choose at night, so you sleep. Everything else works.
- Fit Dusk to your sleep: it can read when you usually fall asleep and wake from Apple Health, or you set the times yourself.
- Apps lock 30 minutes before you fall asleep and stay locked 15 minutes after you wake, to start. Each can grow by 15 minutes after a week with few pauses, up to 60 and 30, or stay where you set it.
- Pick the apps and sites that keep you up. Lock a whole category and keep one app in it open.
- A pause opens your night's locked apps for 10 minutes, after a one-minute wait. You get 3 a week, back every Monday at noon, or choose fewer, or none.
- Other blocks, for study, work or the gym, on their own hours, each with its own pauses.
- Only when you're home, if you like: your night starts when you get there.
- On the Lock Screen: a widget that says when apps lock and open again, and during a pause, when apps open and lock again, counting down to the lock, in the Dynamic Island too.
- Before sleep, or lying awake later: tomorrow's list on paper, slow breathing with a soft tone or a slow pulse you feel, or a word game for bed.
- Dawn, if you like: leave Dusk open on the charger, and the screen stays dark, then brightens over the 30 minutes before you wake. It makes no sound.
- Each morning, last night in plain facts, and a star in your sky for each night the apps stayed locked.
- Turn Dusk off for tonight, for a week, or until you turn it on.
- Your nights and your sky come back after you delete and reinstall Dusk, unless you turn that off in Settings.
- 7 nights free, with nothing charged when they end. Then Lifetime, bought once, or Monthly, which renews until you cancel; without either, it switches off. Settings says which you have and opens Manage subscription. No account. Nothing leaves your iPhone except through Apple's own services.
- Your sleep shows how many nights locked on time, and says so when one didn't.

## TestFlight builds before the first release

For the record, not for the App Store. Each line is a day's builds, with the tags and the decisions they shipped.

- **10 December 2026, v0.2.83 to v0.2.89.** Turn Dusk off for tonight, a week or until turned on (D141). A starry sky behind Tonight, continuing Your sky, with a slowly drifting nebula (D144, D145). Dusk says when nights it's off start using free nights (D146). Keep a copy of your nights, a switch in Settings (D147). A time zone change during a lock no longer lifts it (D148). Each block's saved days are kept (D149).
- **9 December 2026, v0.2.69 to v0.2.82.** A soft held chord for the breathing tone (D129). The heads-up only when chosen, once a night, none away from home (D132). Sleep help in Settings, and Dawn says it makes no sound (D134). No lock outlives its night (D130). Setup and purchase: a plain Not now, honest outcomes, saved progress (D133). The week's lock is said before its night, and growth stops at 60 minutes (D135). Tonight: a steady time, and "locked" for the state (D137). Your sleep compares weeks and tells nights apart; the helpers when lying awake (D138). Each block has its own pauses (D136). Always open inside a category, and breathing without sound (D140). Accessibility: the largest text on the iPhone SE, pauses announced to VoiceOver, 44 pt targets, stronger contrast (D139). Apple Maps named, and the night log left out of backups (D131). Your nights and stars come back after a reinstall (D143). An app on two blocks that are both on says so (D142).
- **5 to 7 December 2026, v0.2.63 to v0.2.68.** Dawn: the screen stays dark, then brightens before you wake (D123). The app icon is Horizon (D125). An unverified purchase no longer says "Nothing was charged" (D122). The block screen's words and buttons for iOS 26 (D127).
- **29 November to 2 December 2026, v0.2.58 to v0.2.62.** Seven free nights, and no price written in the app (D121). Settings' Privacy and Contact (dusk.alders.dev, dusk@alders.dev). The purchase sheet says when the App Store didn't answer (D122).
- **27 and 28 November 2026, v0.2.38 to v0.2.57.** Nothing asks for location at launch (D98). Setup fitted to your sleep (D97). Your sleep leads with your own change, judged weekly (D104, D108). Every screen passes the wordless test (D106). Apple's screen time after bed, in its own row (D109). Learn what helps your sleep, offered once after the first week (D107, D112, D118).
- **23 to 25 November 2026, v0.2.17 to v0.2.37.** The morning card (D69). The escape is a pause: 10 minutes, 3 a week (D67, D70). Setup reaches a first night fast; home is offered after it (D71). One heads-up before each night (D72). Plain words on every screen (D74). Your sky and its landmarks (D79). Apps lock before bed, with a gap that grows weekly (D76). Three small helpers before bed (D80). Easy on the eyes: no pure white (D95).
- **18 to 21 November 2026, v0.2.0 to v0.2.16.** Dusk: the night and other blocks, every screen from the design canvas (D29 onward), Blocks and its editor, Tonight and Your sleep in tabs.
