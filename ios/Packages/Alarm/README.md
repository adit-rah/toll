# Alarm

The wake-up alarm. It decides which alarms iPhone should hold, hands them over, and says "on" only for
one that iPhone lists. It never reads the lock, and the lock never reads it.

**One answer.** `Snapshot.alarmMornings` says of each of the next 7 mornings that iPhone rings then, or
that there's no alarm and why. Every page, message and widget says "alarm" from it, or from
`nextAlarm` and `alarmWeek`, which only read it. A plan's line or `Tonight` says what was wanted, not
what iPhone holds.

| Target | What's in it |
| --- | --- |
| `Alarm` | The rules. The time, the calendar and iPhone's list are handed in. |
| `AlarmDevice` | Apple's AlarmKit. No rules. |

## For whoever calls this

- Give every `AppCommand` to `OwnState.keepAlarm(_:at:)`. It keeps weekend times, one morning's change
  and a nap. The time itself is the plan's alarm line.
- Then, and whenever the app opens or comes back to the front, call `Alarms.update(for:)` and keep the
  answer as the fact `.alarmsHeld`.
- The plan gives `.plannedWakes`: each morning's usual time, and an early start they said yes to.
- `nextAlarm` is what a page may say in one line. `.setYourOwn` means it tells them to set one.
- Call `ImUp.listen` first thing at launch, with what sends the lock its own "I'm up". The alarm stops
  once that's written down.
- Call `AlarmStopped.listen` there too, with what runs `update` again. iPhone's own Stop wakes the app
  without opening it.
- For "Delete everything", call `Alarms.deleteAll(at:)` before the files go.

## How it stays set

One repeating alarm for each day of the week, so nobody has to open the app: iPhone keeps them through
a restart, and they ring by the clock of wherever the phone is. iPhone can't change one morning of a
repeating alarm. For a changed morning, that day's alarm is taken away and single ones are set for it
and the 12 weeks after, and it's put back the next time `update` runs. With the app closed for longer
than that, that day of the week has no alarm.

A single alarm within a day is set by the clock, so it follows someone on a flight. One further ahead is
a fixed moment, because a clock time could mean the wrong day. The weeks after a changed morning are
fixed moments too: iPhone has no repeating alarm that starts later. So after a flight they ring by the
old clock until `update` has run, which any stopped alarm, "I'm up" or opening does. The page says so
when a changed morning is over a day ahead.

## Which choice wins

- The newer of two about the same morning. One about every morning is about the changed ones too.
- An early start is for that one morning. Skipping the lock or a new usual time leaves it, and it never
  wakes anyone later than they'd have been. Taking the alarm away ends it.
- Hard times, shifts, a new baby and the rest move nothing: the time belongs to the person.

A new alarm is set before the old one goes, and a refused one leaves the old in place. With no plan to
read, or a plan that hides its alarm, nothing is taken away.
