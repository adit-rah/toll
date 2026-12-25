# Alarm

The wake-up alarm. It decides which alarms iPhone should hold, hands them over, and says "on" only for
one that iPhone lists. It never reads the lock, and the lock never reads it.

| Target | What's in it |
| --- | --- |
| `Alarm` | The rules. The time, the calendar and iPhone's list are handed in. |
| `AlarmDevice` | Apple's AlarmKit. No rules. |

## For whoever calls this

- Give every `AppCommand` to `OwnState.keepAlarm(_:at:)`. It keeps weekend times, one morning's change
  and a nap. The time itself is the plan's alarm line.
- Then, and whenever the app opens or comes back to the front, call `Alarms.update(for:)` and keep the
  answer as the fact `.alarmsHeld`.
- Ask `Snapshot.nextAlarm` what a page may say. `.setYourOwn` means the page tells them to set one.
- Listen to `ImUp.ups`, and send the lock its own "I'm up".

## How it stays set

One repeating alarm for each day of the week, so nobody has to open the app: iPhone keeps them through
a restart, and they ring by the clock of wherever the phone is. iPhone can't change one morning of a
repeating alarm. For a changed morning, that day's alarm is taken apart into dated ones for 4 weeks,
and put back the next time `update` runs after it.

A new alarm is set before the old one goes, and a refused one leaves the old in place. With no plan to
read, or a plan that hides its alarm, nothing is taken away.
