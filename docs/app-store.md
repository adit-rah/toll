# App Store listing and review notes

Dusk stands for the product name, not chosen yet. When a screen's words change, change this page in the same pull request. The review steps have not been walked on an iPhone: walk them on the exact build before pasting.

## Listing

- **Subtitle (30):** Your chosen apps lock at night
- **Promotional text (170):** Choose the apps that lock at night on your own iPhone. No subscription, no ads, no account.
- **Description:**

  > Dusk locks the apps you choose, on your own iPhone, at night.
  >
  > • Apps lock before you usually fall asleep and unlock when you usually wake. Lock them earlier on any evening you like.
  > • Apple Health can fill in when you sleep, or you enter your times.
  > • "It’s urgent" unlocks your apps at once, for 5 minutes.
  > • A plan for your day around your sleep, with a page that says why for each line.
  > • A widget and controls show your times and lock your apps.
  > • Choose the window behind your evening. Some are free; others are bought once.
  >
  > Locking and everything about sleep are free. No subscription, no account.
  >
  > Dusk isn't a treatment for insomnia or any other sleep disorder. If trouble sleeping keeps coming back, talk to a doctor.
  >
  > Privacy: https://dusk.alders.dev/privacy/

- **Keywords (100):** screen time,sleep,bedtime,wind down,routine,phone,focus,wake up,alarm,widget
- **Category:** Health & Fitness (secondary: Productivity)
- **Age rating, privacy label, purchases:** `docs/apple-setup.md`, section 2.

## Review notes

Paste the quote into App Review Information. Keep it under 4,000 bytes.

> Dusk lets a person lock apps on their own iPhone at night, with Screen Time's individual authorization. It manages nobody else's device. No account and no server.
>
> To see a lock (about 3 minutes, fresh install):
> 1. "Get started", then "Enter my times". Fall asleep: 3 hours from now. Wake up: 8 hours after that.
> 2. Go on through setup. Allow Screen Time when asked and choose any app.
> 3. "Start tonight", choose a window, "Skip for now" on the widget.
> 4. On Tonight, "Lock now", then "Lock apps now".
> 5. Open the app you chose: it is locked.
> To get out: "It’s urgent" unlocks at once for 5 minutes, any number of times. Turning off Dusk's access in iPhone Settings > Screen Time also unlocks. Phone calls still work.
>
> Purchases: windows change only the picture, never the lock. Buy before step 4: the shop is closed from 1 hour before a lock until apps unlock. Settings > Window > a priced window. Restore: Settings > About > Restore purchase.
>
> Friends needs a server this build doesn't have: it says friends can't be reached.
>
> Permissions. Screen Time is needed to lock; the rest are optional and asked when used. Health (read only): sleep and steps. Location: a lock that depends on home, and the sky. Calendar: event start and end times, calendar names. Reminders: a task given a time. Microphone and speech: saying tasks, on device. Alarms: wake-up alarms. Notifications: local.
> Background audio: the voice the person starts for lying awake. A silent loop holds the audio session between its words.
> Background app refresh: lets the app catch up on its times.
>
> Extensions: a DeviceActivity monitor, a shield configuration, a shield action, and widgets with controls.

## Capabilities

| Capability | Where it's declared | Used by |
|---|---|---|
| Family Controls | `App.entitlements`, `Extension.entitlements` | the lock |
| App Groups | the three entitlements files | app, extensions, widgets |
| HealthKit, read only | `App.entitlements`, `NSHealthShareUsageDescription`, `NSHealthUpdateUsageDescription` | sleep and steps; nothing is written |
| Location | both `NSLocation…` keys | home, and the sky |
| Calendar, reminders, microphone, speech, alarms | their `NS…UsageDescription` keys | as in the notes |
| Background audio | `UIBackgroundModes` `audio` | the voice |
| Background app refresh | `UIBackgroundModes` `fetch`, `app.refresh` | catching up |
| `phonetest` URL scheme | `CFBundleURLTypes` | the founders' phone test |
| Privacy manifests | one in each target's folder | UserDefaults CA92.1, boot time 35F9.1, file timestamps C617.1; no tracking, no collected data |
