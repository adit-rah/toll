import Foundation
import Promises
import Words

/// Days when nothing is set to lock tonight, by their choice.
extension Screen {
  mutating func due() {
    lockTime(below: words.notLockedYet)
    if now.lock.span != nil { main = button("lock-now", shared.lockAppsNow) }
  }

  mutating func skipped() {
    if let span = now.lock.span {
      headline(
        words.nextLock(now.day(span.lock)), Phrase(now.clock(span.lock)), words.unlockedTonight,
        opens: true)
    } else {
      headline(words.locking, words.notTonight, words.unlockedTonight)
    }
    if let alarm = now.moment(.alarm), alarm.at > now.now {
      parts.append(.heading(shared.comingUp))
      parts.append(
        .rows([Row("alarm", time: Phrase(now.clock(alarm.at)), words.alarmStillRings)]))
    }
    // The lock names the one after the skipped night, so that's the last with a lock before it.
    let snapshot = now
    let skipped =
      (1...7).lazy.map { snapshot.lockNight.adding(-$0, in: snapshot.calendar) }
      .first { snapshot.usualLock(of: $0) != nil } ?? snapshot.night
    guard let unlock = usualUnlock(of: skipped), unlock > now.now,
      let usual = now.usualLock(of: skipped)
    else { return }
    let label = usual > now.now ? words.lockAfterAll(now.clock(usual)) : shared.lockAppsNow
    main = button("after-all", label)
  }

  mutating func paused(_ until: Date?) {
    if let until {
      // A weekday only names a day within the week.
      let near = until.timeIntervalSince(now.now) < 6 * 86_400
      let day =
        near
        ? Format.weekday(until, in: now.calendar) : Format.monthDay(until, in: now.calendar)
      headline(words.pausedUntil, Phrase(day))
    } else {
      headline(words.locking, words.paused, words.untilTurnedOn)
    }
    comingUp()
    main = button("on", isWithinUsualNight ? words.turnOnAndLock : words.turnOn)
  }

  private var isWithinUsualNight: Bool {
    [now.night.adding(-1, in: now.calendar), now.night].contains { night in
      now.hours(of: night).flatMap {
        night.span(lock: $0.lock, unlock: $0.unlock, in: now.calendar)
      }?.contains(now.now) == true
    }
  }

  mutating func away() {
    headline(words.onlyHome, words.notTonight)
    comingUp()
    if now.mayLockNow { main = button("lock-now", shared.lockAppsNow) }
  }
}
