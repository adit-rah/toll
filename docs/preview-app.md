# The second app

A second app, **Next** (yellow and black icon), holds the unfinished parts, installed beside the everyday one. Its project is `ios/Preview/Preview.xcodeproj`, its id `com.advan.toll.next`, and its only package `ios/Packages/Next`.

## What it can and can't do
- **It can't lock apps.** It has no entitlement and no extension, and runs on the stand-in lock. It says so on screen.
- **Run from Xcode** (development signing) it's the same today. Apple allows Family Controls in development without approval, so a real lock could be tried from Xcode once a part has one. TestFlight would need Family Controls (Distribution) approval for this id and each of its extensions.
- **It shares nothing** with the everyday app: a different id, so its own files, settings, Keychain and notifications; no App Group. `ios/scripts/check-preview.py` fails the build if that changes, or if the everyday app's project takes in its code.
- **Only internal testers get it.** Its Xcode Cloud workflow archives as *TestFlight (Internal Testing Only)*, which Apple never accepts for external testers or the App Store. Nothing is sent unless the workflow says so, and `preview` checks the uploaded build.

## Adding something to try
A part joins `Next` (`ios/Packages/Next/Package.swift`) and adds its row to `TryList.swift`: what it is, what's real and what's a stand-in. See a screen with the render scenario `new-<what>`.

## When a build goes out
`.github/workflows/preview.yml` runs after a green build of `main`, and once a day at 09:23 UTC. It makes a `next-YYYYMMDD-HHMM` tag, which Xcode Cloud builds, only if:
- the second app or a package it loads changed since the last `next-*` tag, and `gate` is green;
- no `next-*` tag was made today (UTC);
- its workflow is safe, and no other workflow would build the tag;
- under 18 Xcode Cloud hours have been used this calendar month, by both apps together;
- TestFlight would give it to the founders only.

"What to test" is the merged commits' own first lines since the last tag, at most 5. The version is `0.1.0` (`ios/Preview/Preview.xcconfig`), the build number Xcode Cloud's. A build that fails isn't retried: use **Rebuild** in Xcode Cloud.

**Cost:** the Apple Developer Program includes [25 compute hours a month](https://developer.apple.com/xcode-cloud/get-started/). The everyday app's last five builds took about 6 to 23 minutes each. This one has a single Archive action and very little code; expect a few minutes, and read the real figure after the first build.

## One-time setup (about 10 minutes)
In this order. Only the account holder can do these.

1. **Look at today's workflow** (1 min). App Store Connect → the everyday app → Xcode Cloud → Manage Workflows → its workflow → Start Conditions. Tag Changes must say **Tags beginning with v**, not Any Tag. Change it and Save if not. *Worked:* it reads "Tags beginning with v".
2. **Run it from Xcode** (3 min). On the Mac, `git pull` on `main`, open `ios/Preview/Preview.xcodeproj`, pick your iPhone, press Run. *Worked:* a yellow **Next** icon sits beside the everyday app and opens on the list. This also registers `com.advan.toll.next`.
3. **Make the app record** (2 min). App Store Connect → Apps → **+** → New App: iOS, any free name (it's seen only here and in TestFlight), English (U.S.), bundle ID `com.advan.toll.next`, SKU `next`, Full Access. *Worked:* its page opens with a TestFlight tab. Never add it to an App Store submission.
4. **Make the group** (1 min). That app → TestFlight → **+** beside Internal Testing → name it `Founders` → Create → add yourself. *Worked:* your name is under Testers.
5. **Make its workflow** (3 min). In Xcode, with `Preview.xcodeproj` open: Report navigator → Cloud → Get Started → product **Preview** → Edit Workflow:
   - Start Conditions: delete Branch Changes; **+** → Tag Changes → Custom Tags → **Tags beginning with** `next-`.
   - Actions: only **Archive – iOS**, scheme `Preview`, Distribution Preparation **TestFlight (Internal Testing Only)**.
   - Post-Actions: **+** → TestFlight Internal Testing → group `Founders`.

   Save, then finish the sheet. If it offers Start Build, choose `main`. *Worked:* Manage Workflows shows exactly the above, and a started build turns green.
6. **Send the first one** (1 min, then wait). GitHub → Actions → **preview** → Run workflow, on `main`. *Worked:* the run's summary says "Sending", later "for internal testing only", and TestFlight on your iPhone offers **Next**. If it says "Nothing sent", it says why.
