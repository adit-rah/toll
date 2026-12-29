# The post office

One small server that passes sealed notes between friends' phones. It can't open what it carries.
**Nothing here is deployed.** It runs and is tested on your own machine only.

The phone's side is `ios/Packages/PostOffice`, the only part of the app that may use the network.

```sh
npm ci && npm run check && npm test          # the server
npm run local                                # on http://127.0.0.1:8787, with a pretend Apple
POST_OFFICE_URL=http://127.0.0.1:8787 swift test --package-path ../ios/Packages/PostOffice
```

It needs Node 22.18 or later, and runs on Cloudflare Workers with a D1 database. No runtime dependencies.

## The four calls

Each is a `POST` with a JSON body, so no box number is ever in an address. There's one `GET`, `/up`, for
the watch: it says `up` or `down` and nothing else.

| Call | Body | Signed by the owner | Does |
| --- | --- | --- | --- |
| `/open` | `box`, `key`, `version`, `holder`, `alert`, `widget`, `passes`, `until`, `cancelled`, `spent`, `take`, `stamp` | Yes | Makes a box, or changes it. `passes`, when given, is the whole list: one left out stops working. One named in `cancelled` or `spent` never works again. `until` gives each waiting link's pass the day it stops, whether or not the phone comes back |
| `/leave` | `box`, `pass`, `note`, `shows` | No. The pass is enough | Keeps the note and asks Apple to wake the phone, or drops it. Says `ok` either way |
| `/collect` | `box`, `key`, `holder`, `have`, `stamp` | Yes | Erases the notes named in `have`, then hands over what's waiting, up to 90, says if there's more, and gives the box's pass hashes and version |
| `/close` | `box`, `key`, `holder`, `take`, `stamp` | Yes | Erases everything about the box, and remembers for 400 days that it was closed |

The signature (Ed25519, in a `signature` header) covers the path, a new line and the body. A stamp more
than 5 minutes off is refused with the server's time, and the phone tries again with it. Whoever can't
sign is answered 403 whether the box is there or gone.

A box's number is a hash of its owner's signing key, so no one else can ever claim it, erased or not.

`version` names the box as the phone last knew it. If it has changed since, nothing changes, and the
answer (409) gives the version and pass hashes that are there; the phone says its change again on top,
once. So a late copy of a call, or a phone with an old list, brings back no cancelled pass and no
closed box.

**One iPhone acts for a person**, and the server keeps which. `holder` is a random mark that iPhone
made for this box alone; no friend ever sees it. A signed call with any other mark changes nothing and
is handed nothing: it's answered `moved`, and only once the signature is right. Moving is
something a person does ("Use Friends on this iPhone?"): `/open` with `take` gives the box its new
holder, drops the old iPhone's addresses, and answers with the box's passes, the people's passes that
are cancelled, and apart from those the links' passes that are.
What the server says is gone is gone, however old that iPhone's copy is. A pass it has never heard of
stays. Every waiting link ends. `take` on `/close` is for starting fresh: it closes the older box.

**An answer counts only in the server's words.** Each is JSON with a `word` and the `box` that was asked
about. The phone acts only when both, and the status, are right; anything else, from whoever sent it,
is as if nothing came back: nothing changes, and it's asked again later.

| `word` | Status | Means |
| --- | --- | --- |
| `ok` | 200 | Done |
| `closed` | 200 to `/close`, 410 otherwise | The box is closed |
| `gone` | 404 | There's no such box |
| `moved` | 409 | Another iPhone holds it |
| `changed` | 409 | It has changed since the phone last knew it |
| `stale` | 401 | The stamp is off; `now` says the server's time |
| `refused` | 403 | The signature is wrong. It says nothing about the box |
| `tooMany` | 429 | Over a limit |
| `notANote` | 400 | The call is malformed |

Asking to close is no visit: a box that can't be closed still goes after 90 days nobody opens it.

`/leave` is signed by nobody, so the server can't know which of someone's iPhones sent a note. The
phone asks first, unless the server answered it within the last minute.

**Removing someone is for good**, and happens at once, at any hour. It names the pass in `cancelled`,
and counts whatever the version. The server never takes a cancelled pass for that box again: it
leaves it out of any later list and says so. Letting them back makes a new pass. Removing a person
also ends every link made before, since they may hold one. They are never told. A link's own pass,
cancelled, goes in `spent` with the day the link ends, and is forgotten that day.

**What the phones keep** is in iCloud Keychain: the box's keys, and one item for each friend, removal,
waiting link, and for Friends being off. Only the iPhone that holds the box writes them. iCloud brings
them in any order, so a removal or turning off, once written, wins. An answer to a link this iPhone
hasn't heard of yet is left at the server until the link comes. An answer counts if it was sent while
the link was good, with two days of room.

**What's kept about a removal:** only a hash of the cancelled pass, which is a random number that holds
no name and nothing about the person. It's kept as long as your box is, and for 400 days after the box
is gone, at most 500 of them. Those the box never had are dropped first, then the oldest. A link's is
kept until the link's last day, at most 100. That a box was closed is kept as a hash of its number for
400 days.

Limits:

- Every note is 1,024 bytes and ends within 48 hours, a held one within 30 days.
- Each pass brings 12 notes in any hour and 20 in any day (rolling, by whole hours).
- A box takes 40 passes. With none it's erased after 7 days, and unvisited after 90 days (up to 98).
- New boxes: 10 an hour from one network address, counted in the Worker's memory and never written
  down, and none past 200,000 in all. Open boxes carry on.
- A request over 8 KB isn't read to its end.

## What someone with all of the server could learn

"All of it" means the database and its history, the logs, the secrets, the Cloudflare account, and
the power to change the code.

**They can't learn** what a note says, an email address or a phone number. **No name is ever sent**, not
even sealed: what someone calls a friend is typed on their own phone and stays there. A note's seal is
made with a key only the two phones can work out, and the sender's key is inside it. The keys friends
seal to never reach the server.

A note stays until its owner's phone says it's done with it, which it does once the app has saved what
it said, or for 48 hours at most. So if Friends moves first, the other iPhone is handed it. `have` names
notes by a hash of their sealed bytes.

**From the database, as it is at one moment:**

1. For each box: its number, the owner's signing key, the two addresses Apple gave, the week the owner
   last came by, how many times it has changed (the version), and, if it has no pass, since which day.
2. How many passes a box has: roughly how many friends and unanswered invitations, and which are
   waiting links, with the day each stops. Their hashes are kept in the order of the hashes, not of their
   making.
3. Waiting notes: which box, the order they came in among that box's, and the end of each to the nearest
   6 hours. No sender, no pass, no kind.
4. A hash of every note left in the last 48 hours (30 days for a held one), collected or not, with its box. So how many each box got.
5. For each pass used in the last day: how many notes it brought in each hour. So, how often and at what
   hours one unnamed friend writes to a box. If one pass was used, the box's recent notes are its.
6. A hash of each closed box's number, and the week. Someone who already has a number can learn it closed.
7. For each box that has cancelled a pass: a hash of each, the week, whether the box had it, and for a
   link's the day the link ends. So how many were removed.
8. For each box: its holder's mark and the week it was set. The mark says nothing about the phone, and
   is different for every box. From the history, that someone moved to another iPhone.

Nothing in it says which box belongs to the person writing.

**From the database's history.** D1 can't be told to forget: it keeps every earlier state for 30 days on
the paid plan, which is the one to be used (7 on the free one). So "erased" means gone from the server's use, not gone from
someone with the account. In that window they can see:

9. When each note arrived and was erased, to the second, so when a box's owner opens the app (never
   between midnight and 5:00 am their time: the phone asks nothing then, except to remove someone or close the box).
10. Closed boxes and collected notes (still sealed).
11. New friendships, probably: a new box appears, a note reaches another box, and both boxes' passes
   change within a minute or so. This links two numbers.

**By watching requests as they happen** (changing the code, or Cloudflare itself):

12. The network address of each phone, and so **who talks to whom**: the address that leaves a note for
   one box is the address that collects another. The sender's box number isn't sent with a note, but
   this finds it. It also shows roughly where someone is.
13. The exact time of every note, and whether it asks for a notification. Only "Go to bed", turning in
   together and a gift do, so those three can be told from the rest.
14. A gift is several notes at once, because Apple's receipt doesn't fit in one. It can be picked out.
15. Passes as they're used. Holding one lets someone leave notes for that box, within its limits. The
    phone drops them, since it can't be made to believe a note no friend sealed, but a notification
    still shows.

**Apple** learns each phone's address, when it's pushed to, which kind of push, and for a notification sees the sealed note. For a widget refresh Apple gets
only the note's hash.

**Outside this code,** Cloudflare counts requests and keeps network addresses in its own dashboards
whatever the Worker does.

So: **"can't tell what a note says" holds. "Can't tell who sent it" holds for what's stored and logged
at one moment, not against someone watching requests (12), and not certainly against the history (11).**
Four calls can't close this. It would take a second company between the phones and this server that
hides network addresses (Oblivious HTTP), which is a second server.

## What keeps it small

- No logs: the code writes none, `observability` and `logpush` are off, and an error answers 500 and
  says nothing. A test fails if a `console.` appears.
- No analytics and no third-party code.
- Times are no finer than needed. There's no delivered, seen or online.
- `/leave` answers `ok` to every well-made note: kept, over a limit, on a cancelled pass, or for a box
  that's closed or erased. A sender never learns that they were removed, or when their friend came by.
  Each takes the same trips to the database. How long the answer takes can still differ a little.
  Apple is asked after the answer has gone.
- Each push carries the note's hash as Apple's collapse id, so a repeat shows once.

## What the Friends screens say

`friendsHere` and `openBox` give the states.

| State | How a screen knows | What it says, and offers |
| --- | --- | --- |
| Not set up | `friendsHere` is `notFound` | Friends, and how to start. Starting waits a minute for iCloud (`waitForICloud`) |
| Looking | `openBox` throws `looking` | "Still looking for your friends. A new iPhone can take a while to get them from iCloud." Try again, or **Start fresh**: "Your friends will have to be added again." |
| Here | `friendsHere` is `here` | The friends and their windows |
| Held elsewhere | `friendsHere` is `elsewhere`, on an iPhone that hasn't had it | "Friends is on your other iPhone." **Use Friends on this iPhone?** "The other one will stop, and links you haven't had an answer to will stop working." |
| Moved | the same, or `movedAway`, on an iPhone that had it | "Friends has moved to your other iPhone." Nothing old is shown as if it were new, and nothing is sent. **Use Friends on this iPhone?** |
| Off | `closeBox` was called | As not set up |
| Not at night | `openBox` throws `PostError.notNow` | Between midnight and 5:00 am nothing is asked, a move included. Say that it's the hour, never that the phone is offline (that's `offline`). The choice is kept; nothing moves until it's tapped again |

Turning Friends off goes through the holder check like everything else. On an iPhone it has moved from,
only what's on that iPhone goes, `closeBox` throws `movedAway`, and the screen says to turn it off on
the iPhone that holds it. "Delete everything" there deletes only what's on that iPhone. The other
iPhones are told it's off only once the server has closed it.

`closeBox` always asks the server, and keys go only when it says the box is closed or gone. Deleting
everything (`deleteBoxes`, then `goOnClosing` at later launches) writes "close it" for every box
there's any sign of, and each gets its own answer: closed, held elsewhere, waiting, or without the keys
to ask. That wish is this iPhone's own, and stands until the server says closed or the person chooses
to use the box here, which is written before anything is sent.

Limits, each with a test that marks it:

- An iPhone that hasn't heard it was moved from says Here until the server next answers it. If it
  writes its copy of the box last, the new one can say Held elsewhere; **Use Friends on this iPhone?**
  puts it right.
- If the answer to a move is lost, neither iPhone says Here until it's tapped again on one of them.
- A note the old iPhone had taken and not finished with comes to the new one, unless it's over 48 hours
  old by then. One finished with while the old one couldn't reach the server can come to both.

## What makes something leave a phone

**To a friend**, what the person has just tapped to send them, and nothing that a phone decided by
itself. Three things may follow that tap late: what couldn't go (it's retried when the app is opened,
and held, below), the "your gift came" line and a new pass in place of a link's, both of which go
with the next thing tapped to that friend. An answer to a link that couldn't go waits for that next
tap too.

**Held notes.** What isn't read the moment it arrives (take down, a window, time zone or usual-hour
change, "your gift came", a gift sent again, a greeting) is always held, and so is anything retried.
It's given out at the next 18:00 UTC, the same moment for every sender there is. Every answer to a
link is held too: by day (9 am to 9 pm on the sender's clock) for 2 to 15 minutes, otherwise until a
random minute of the day ahead. A note that overtakes an answer stays at the server until the reader
has the answer.

The sender's phone names the release as `at` with `held: true` on `/leave`. The server keeps no time
zone. It checks that `at` is a whole minute at most 25 hours ahead, and otherwise answers `stale` with
its own time, so the phone keeps the note and asks again. An 18:00 that has already passed means the
next one. It never says `at` back. At release it pushes for every held note as it would have on
arrival (the every-minute cron, 500 a minute). Held notes come by release time and then by hash.

**What the server knows:**

- each box's number, owner key, pass hashes, and where Apple delivers to it;
- each waiting note's sealed bytes (all 1,024 long), when it ends (to 6 hours), and, if held, when
  it's given out;
- which held notes aren't for 18:00, so which are answers to a link;
- that a phone was heard from at the moment it hands in or collects, at night when a held note is tapped then;
- counts per box and pass for each hour, for a day.

A held note that isn't collected is kept 30 days, so a take down reaches a phone that's been away.
The database's own history keeps each row as long as any other.

### What a fetch tells the server

When each phone's app is opened, to the second, from which network address, and which notes it had
saved. Fetching at fixed times by day wouldn't hide that. iPhone runs background work when it chooses,
largely by how the phone is used, not at a time the app sets. A fixed time would also leave a friend's
note unseen until it came, and every tap that sends would still show the phone in use.

## The night

A phone asks little of the server between midnight and 5:00 am by its own clock: a note arriving
then would say someone was awake. What goes is what no friend can see: a removal, closing the box,
and a held note the person has just tapped.

## Words for the privacy page

For when Friends is in the app:

> When you remove a friend, the server keeps a scrambled form (a hash) of the random number that let
> them write to you, so it can never be used again. It holds no name and nothing about them. It's kept
> while you use Friends, and for 400 days after your mailbox is erased for not being used. Turning
> Friends off erases it, and keeps only a scrambled form of your mailbox number for 400 days. Your
> friends list, who you removed and your mailbox's keys are kept in your iCloud Keychain. Friends works
> on one iPhone at a time: your mailbox keeps a random number saying which, made for it alone.

## Other things to know

- "Erased" means from the database in use. Its history keeps it for the days above, still sealed.
- The limits are each way: the server doesn't know which two passes make a pair. The phone holds back
  what would be over them.
- Closing a box leaves the notes its owner had already sent: they're in friends' boxes, unsigned.
- Anyone can open boxes. The brake above is per Worker and forgets, so there's a rate limit at
  Cloudflare too (step 6 below).
- The hourly sweep erases old boxes 500 to a transaction, well inside
  [D1's limits](https://developers.cloudflare.com/d1/platform/limits/): 10,000 queries a run on the paid
  plan, 30 seconds a query, 10 GB a database, 30 days of history. Prices:
  [Workers](https://developers.cloudflare.com/workers/platform/pricing/) (from $5 a month, 10 million
  requests) and [D1](https://developers.cloudflare.com/d1/platform/pricing/) (50 million rows written and
  5 GB included). Read on 25 December 2026.

## The invitation page

An invitation link carries the window's look in its path, and after the `#` the box number, the sealing
key, a pass that works until it's cancelled, a one-time secret and the time zone, if shared. A browser doesn't send that part to the server. The page a
link opens draws the window from the path, so **it needs no script at all**, and should be served with a
`Content-Security-Policy` that lets none run (`default-src 'none'`, plus its own styles and pictures).
Whoever controls the page, its host or its domain could still add one, read the keys, or swap them for
their own and sit between two friends. It isn't built here.

## The ceiling and the watch

**The ceiling** is in the server: 100,000 calls in one UTC day, from everyone together
(`mostCallsADay`; the variable `MOST_CALLS` overrides it). Past it every call is answered 429 before it
is read, and the phone tries again later. That is about 3 million a month, inside what the paid plan
includes. Two things it can't do. A call turned away still reaches the Worker, so Cloudflare counts it:
step 6 stops a flood before that. And one person who uses up a day shuts everyone out until midnight UTC.

**The watch** (`src/watch.ts`, a second Worker) looks every 15 minutes and emails one address. An alarm
holds counts and a status, and is sent again every 6 hours while it lasts.

| Subject | Means |
| --- | --- |
| `post office: down` | `/up` didn't answer 200: the server or its database can't be written |
| `post office: database` | The watch couldn't read the counts |
| `post office: full` | Today's ceiling is reached: everyone is refused |
| `post office: half` | Half of it is used |
| `post office: turning` | At least 10 calls, and half of those since the last look, were turned away |

It runs at Cloudflare too, so it says nothing if Cloudflare is down, the account is stopped or the watch
itself fails. Nothing outside Cloudflare is used.

## How to put it live

Only on a decision to do it. About 10 minutes on your own computer, from this folder, with a domain
that's on the Cloudflare account. Keys are typed or read there, never written in the repo or a chat.
**Don't commit what you fill in.** `W` stands for `npx wrangler@4`. The expected lines are from
wrangler 4.177, and this list hasn't been run against a real account.

The domain's mail: the watch sends through Cloudflare Email Routing, which takes over a domain's
incoming mail. **Use a domain that receives no mail elsewhere.**

```sh
npm ci && npm run check && npm test          # 0 failures
W login                                      # "Successfully logged in."
W d1 create post-office                      # "Successfully created DB", and a database_id
```

1. Put that `database_id` in both `wrangler.toml` and `wrangler.watch.toml`. In `wrangler.toml` fill
   `APPLE_KEY_ID`, `APPLE_TEAM_ID`, `APPLE_TOPIC` (the app's bundle id), and add under `preview_urls`:
   `routes = [{ pattern = "post.example.com", custom_domain = true }]`. In `wrangler.watch.toml` set
   `SERVER = "https://post.example.com"`.
2. The tables, the server, and Apple's push key (the `.p8` file):

```sh
W d1 execute post-office --remote --file=schema.sql      # "Executed ... queries"
W deploy                                                 # "post.example.com (custom domain)", "schedule: 17 * * * *"
W secret put APPLE_KEY < /path/to/AuthKey_XXXXXXXXXX.p8  # "Success! Uploaded secret APPLE_KEY"
curl https://post.example.com/up                         # up   (a new domain can take a few minutes)
curl -X POST https://post.example.com/collect -d '{}'    # {"word":"notANote"}
```

3. Email, once: `W email routing enable example.com` ("Email Routing enabled"), then
   `W email routing addresses create you@wherever.com` and click the link that arrives there.
4. The watch:

```sh
W deploy -c wrangler.watch.toml                    # "schedule: */15 * * * *"
W secret put ALARM_TO -c wrangler.watch.toml       # type the address you verified
W secret put ALARM_FROM -c wrangler.watch.toml     # type watch@example.com
```

5. Try the alarm: `W deploy -c wrangler.watch.toml --var SERVER:https://post.example.com/no`. Within 15
   minutes "post office: down" arrives (look in spam too). Then put it back and forget the test:
   `W deploy -c wrangler.watch.toml` and
   `W d1 execute post-office --remote --command "DELETE FROM watched"`.
6. In the Cloudflare dashboard:
   - The domain, Security, rate limiting rules: for requests to `post.example.com`, by IP, more than
     50 in 10 seconds, block.
   - Manage Account, Billing, Billable Usage: a budget alert. It only emails, a day late, covers the
     whole account and leaves out the plan's fee.
7. The app: put both addresses, the server's and the one invitation links begin with, in
   `ios/Packages/Start/Sources/StartDevice/PostPlace.swift`. Until then its Friends pages say that
   friends can't be reached yet, and it asks no server anything.

**Turn it off:** `W deploy --var MOST_CALLS:0` refuses every call and keeps everything (the watch says
nothing about it). `W deploy` turns it back on. To remove it, and everything in it, for good:

```sh
W delete -c wrangler.watch.toml && W delete && W d1 delete post-office
```

## Still to do

Not done by the steps above:

1. An Apple push key from the developer account.
2. Check that a Worker's requests to Apple go through over HTTP/2. **Not proven.**
3. A web address for invitation links, and the page above.
