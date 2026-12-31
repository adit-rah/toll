# What's true now

One page, at most two. It wins over every other document here. If the app and this page disagree, fix whichever is wrong in the same change. Last checked against the code 30 December 2026, not on an iPhone.

## What this is
An iPhone app that helps someone sleep. A plan decides and tools follow; the lock is the first tool. The app is being rebuilt from the inside, part by part, and it works at every commit. The design lives in a private repo.

## What's in the app today
"Built" here means merged and tested. The app has been opened, set up and used on an iPhone. Nobody has noted a whole night there yet, locked in the evening and open in the morning.
- **The app opens on the new pages** (`Screens`, drawn by `Stage`, put together in `RunningApp`), with the real lock. The developers' page and its list of things to try, a made-up lock among them, are for builders.
- **The new lock is built.** The monitor, the locked app's page and its buttons load it and nothing of the earlier version. On a phone that had the earlier version, the first wake unlocks what that locked and stops its timers, and the app's start begins the new lock with what was saved (`Starter`). Nothing the earlier version saved is changed.
- **When the app doesn't open.** After two openings in a row that crashed or hung before the first page had stayed 5 seconds, the next is a bare one: whether apps are locked, "It's urgent", a way to call or text for help, "Share what happened" and "Try again". Its "It's urgent" asks the lock first. When the lock doesn't answer, it opens apps without it, asks iPhone for the timer that locks them again 5 minutes later, and says so when iPhone refuses. The same page comes up when the plan can't be read for a few seconds, and goes when the file answers. Nothing is unlocked because of it.
- **When something can't be saved,** the change stays on the page, is kept beside its file when that's possible, and is tried again. If that lasts a minute by day, a line on the home page says so once that day.
- **One look on every page.** The window is the page: the words stand in the sky, the light goes down with the evening and sets as apps lock, and what can be done stands on the land. The pages beside it are plain, in the color of the same hour. What a page is made of comes from one list of kinds (`Page.Layout`), one table of gaps (`Look/Gap.swift`, `StageRules/Gap.swift`) and one set of parts (`Part`). There's no card, and the light is never pulled: "Lock now" is a button.
- **Windows.** The shop sells them through the App Store. A window can be shared as a picture or a short film with nothing about the person in it, made on the phone and deleted when the share sheet closes.
- **Friends** can't be reached yet: there's no post office address (`PostPlace`). A store build is refused while that's so, and while the app loads `Next` or the developers' diary (`docs/releasing.md`).
- **The earlier version** is gone but for the package `SleepModel`, which nothing loads. What it saved is still read. The app asks for location only for "Only at home" or the person's own sky.

## Rules that changed in December 2026
| Before | Now |
| --- | --- |
| Free nights, then a purchase | Locking is free for good. Windows are the only thing for sale |
| The old spec was the source of truth | This page is |
| "Unlock" was a banned word | Lock and unlock are the words |
| Nothing ever leaves the phone | Still true, except a sealed note someone sends to a friend. Only that part may use the network |
| No tests of screens | Pictures of screens are compared |
| Stacked branches | One short branch each, from `main` |
| Motion from the old design document | 8 movements, picked by one rule |

## Which documents still hold
- **Right:** `controls.md`, `learned/`, `teams.md`, `renders.md`, `releasing.md`, `local-mac.md`, `site.md`, and the layers and data rules in `architecture.md`.
- **History, not instructions:** `decisions.md`, `icon/`. The old screens' flows, design documents and audit are deleted. Git has them, and older comments still name them.
- `saved-data.md` says how a saved file changes shape.
- **Rewritten against the code on 28 December:** `app-store.md`, `release-notes.md`, `privacy.md`, `apple-setup.md` and `device-protocol.md`, which is now short. Nobody has walked the review steps on an iPhone, and the privacy page isn't published until a founder has read it.

## Words in the code
Older code says `Block`, `Door`, `Gap`, `Trial`, `Dawn`. New code says what the thing is: `Lock`, `Unlock`, `Plan`, `Window`, `Message`, `Friend`. Rename as a part is replaced. Names in saved files, the App Group, the Keychain, links and product ids never change.
