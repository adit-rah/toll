# What's true now

One page, at most two. It wins over every other document here. If the app and this page disagree, fix whichever is wrong in the same change. Last checked 25 December 2026.

## What this is
An iPhone app that helps someone sleep. A plan decides and tools follow; the lock is the first tool. The app is being rebuilt from the inside, part by part, and it works at every commit. The design lives in a private repo.

## What's in the app today
- **The first page** of the new app (`Next`): a list of what can be tried. The stand-in lock is for a made-up person and locks no app. **The lock on this iPhone** is the real one, on a plain page: allow Screen Time, choose apps, set the times.
- **When the app doesn't open.** After two openings in a row that crashed or hung before the first page had stayed 5 seconds, the next is a bare one: whether apps are locked, "It's urgent", "Share what happened" and "Try again". A way to call or text for help joins it when the help page is built. Its "It's urgent" asks the lock first. When it doesn't answer, it opens apps without it, asks iPhone for the timer that locks them again 5 minutes later, and says so when iPhone refuses. The app does the same while it has no lock to ask. The same page comes up when the app is open and its plan can't be read for a few seconds, as when another program holds the lock's file; it goes away when the file answers, and nothing is unlocked because of it. Nobody has seen either on an iPhone.
- **When something can't be saved.** A change to the plan or to what messages said stays on the page, is kept beside its file when that's possible, and is tried again. If that lasts a minute by day, a card page says so once that day. No page opens it yet: the home page needs one line for it.
- **The new lock is built. Nobody has seen it on an iPhone yet.** The monitor, the locked app's page and its buttons load it and nothing of the earlier version. On a phone that had the earlier version, whichever extension is woken first unlocks what that locked and stops its timers. The app's start then has to begin the new lock with what that version saved, and that isn't joined yet, so nothing locks there until it is. The new lock starts at the next lock time. Nothing the earlier version saved is changed.
- **Sharing a window.** Touch and hold the window on "Your window" for a picture or a 6-second film of it: the view under one made-up evening sky, with the app's name and nothing about the person. It's made on the phone when they tap share, and the file goes when the share sheet closes. Nobody has seen either made on an iPhone.
- **The earlier screens** (Tonight, Blocks, Your sleep, Settings, setup, Dawn and buying) are deleted, with their words, their sky settings and the rules of what they showed. Git has them. The rules only they used went with the packages that held them.
- **The earlier version's code is gone,** but for some of its lock inside `Lock`, which nothing loads. What it saved is still read. The app doesn't talk to the App Store. It asks for location only when someone turns on "Only at home" or asks for their own sky.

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
- **Right:** `teams.md`, `renders.md`, `releasing.md`, `local-mac.md`, `site.md`, and the layers and data rules in `architecture.md`.
- **History, not instructions:** `decisions.md`, `icon/`. The old screens' flows, design documents and audit are deleted. Git has them, and older comments still name them.
- `saved-data.md` says how a saved file changes shape.
- **Out of date until the store pages are rewritten:** `app-store.md`, `release-notes.md`, `privacy.md`. Submit nothing from them.
- `device-protocol.md` has 606 checks and will be replaced by about 15 that can stop a release. `apple-setup.md` is right about IDs and wrong about products and the age rating.

## Words in the code
Older code says `Block`, `Door`, `Gap`, `Trial`, `Dawn`. New code says what the thing is: `Lock`, `Unlock`, `Plan`, `Window`, `Message`, `Friend`. Rename as a part is replaced. Names in saved files, the App Group, the Keychain, links and product ids never change.
