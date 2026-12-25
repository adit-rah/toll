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

Each is a `POST` with a JSON body, so no box number is ever in an address.

| Call | Body | Signed by the owner | Does |
| --- | --- | --- | --- |
| `/open` | `box`, `key`, `alert`, `widget`, `passes` (hashes), `stamp` | Yes | Makes a box, or says everything about it again. A pass left out is cancelled |
| `/leave` | `box`, `pass`, `note`, `shows` | No. The pass is enough | Keeps the note and asks Apple to wake the phone |
| `/collect` | `box`, `have`, `stamp` | Yes | Erases the notes named in `have`, then hands over what's waiting, up to 90 |
| `/close` | `box`, `stamp` | Yes | Erases everything about the box |

The signature (Ed25519, in a `signature` header) covers the path, a new line and the body. A stamp more
than 5 minutes off is refused with the server's time, and the phone tries again with it.

Limits: every note is 1,024 bytes; a note ends within 48 hours; 30 notes a day for each pass; 40 passes
a box; a box its owner hasn't come by in 90 days (up to 98) is erased.

## What someone with all of the server could learn

"All of it" means the database and its history, the logs, the secrets, the Cloudflare account, and
the power to change the code.

**They can't learn** what a note says, a name, an email address or a phone number. A note's seal is
made with a key only the two phones can work out, and the sender's key is inside it. The keys friends
seal to never reach the server.

A note stays until its owner's phone says it has saved it, which it does straight away, or for 48 hours
at most. `have` names notes by a hash of their sealed bytes.

**From the database, as it is at one moment:**

1. For each box: a random number, the owner's signing key, the two addresses Apple gave, the week the
   owner last came by.
2. How many passes a box has: roughly how many friends and unanswered invitations.
3. Waiting notes: which box, and the end of each to the nearest 6 hours. No sender, no pass, no kind.
4. For each pass used today: how many notes it brought. So, how often one unnamed friend writes to a box.

Nothing in it says which box belongs to the person writing.

**From the database's history.** D1 can't be told to forget: it keeps every earlier state for 7 days on
the free plan and 30 on the paid one. So "erased" means gone from the server's use, not gone from
someone with the account. In that window they can see:

5. When each note arrived and was erased, to the second, so when a box's owner opens the app (never
   between midnight and 5:00 am their time: the phone asks nothing then).
6. Closed boxes and collected notes (still sealed).
7. New friendships, probably: a new box appears, a note reaches another box, and both boxes' passes
   change within a minute or so. This links two numbers.

**By watching requests as they happen** (changing the code, or Cloudflare itself):

8. The network address of each phone, and so **who talks to whom**: the address that leaves a note for
   one box is the address that collects another. The box number isn't sent with a note, but this finds
   it. It also shows roughly where someone is.
9. The exact time of every note, and whether it asks for a notification. Only "Go to bed", turning in
   together and a gift do, so those three can be told from the rest.
10. A gift is several notes at once, because Apple's receipt doesn't fit in one. It can be picked out.
11. Passes as they're used. Holding one lets someone leave notes for that box, up to 30 a day. The
    phone drops them: it can't be made to believe a note no friend sealed.

**Apple** learns each phone's address, when it's pushed to, which kind of push, and sees the sealed note.

**Outside this code,** Cloudflare counts requests and keeps network addresses in its own dashboards
whatever the Worker does.

So: **"can't tell what a note says" holds. "Can't tell who sent it" holds for what's stored and logged
at one moment, not against someone watching requests (8), and not certainly against the history (7).**
Four calls can't close this. It would take a second company between the phones and this server that
hides network addresses (Oblivious HTTP), which is a second server.

## What keeps it small

- No logs: the code writes none, `observability` and `logpush` are off, and an error answers 500 and
  says nothing. A test fails if a `console.` appears.
- No analytics and no third-party code.
- Times are no finer than needed, and `/leave` answers the same whether its owner is asleep, awake or
  has just collected. There's no delivered, seen or online.

## The night

A phone asks nothing of the server between midnight and 5:00 am by its own clock: a note arriving then,
or a trace of the phone here, would say someone was awake. The one exception is closing the box, which a
person asked for. The phone's side keeps to it in the one place that reaches the server, so nothing built
on top can forget. The server doesn't check, since it would need each phone's time zone.

## Other things to know

- "Erased" means from the database in use. Its history keeps it for the days above, still sealed.
- "30 a day for a pair" is 30 each way: the server doesn't know which two passes make a pair.
- Closing a box leaves the notes its owner had already sent: they're in friends' boxes, unsigned.
- Anyone can open boxes. Before it goes live, give it a rate limit at Cloudflare.

## Before it goes live

Only on a decision to do it.

1. A Cloudflare account. Free covers 100,000 requests a day and keeps 7 days of history; the paid plan
   is $5 a month and keeps 30. **Recommended: free**, for the shorter history, until it isn't enough.
2. `wrangler d1 create post-office`, put its id in `wrangler.toml`, apply `schema.sql`.
3. An Apple push key, as the secret `APPLE_KEY`, with `APPLE_KEY_ID`, `APPLE_TEAM_ID` and `APPLE_TOPIC`.
4. Check that a Worker's requests to Apple go through over HTTP/2. **Not proven.**
5. A rate limit, and a web address for the server and for invitation links.
