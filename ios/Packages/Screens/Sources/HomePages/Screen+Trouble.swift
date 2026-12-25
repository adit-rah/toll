import Foundation
import Promises

/// Something is off. The problem takes the big time's place, with one way to fix it.
extension Screen {
  mutating func broken(_ fault: LockState.Fault) {
    let apps = words.wontLock(now.lock.apps)
    switch fault {
    case .accessOff:
      trouble(words.iPhoneTurnedOff, apps, fix: ("access", words.turnAccessBackOn))
    case .appsGone:
      trouble(words.appsAreGone, words.chooseAgain, fix: ("apps", shared.chooseApps))
    case .timersRefused:
      trouble(words.timesRefused, apps, fix: ("retry", words.tryAgain))
    case .filesUnusable:
      trouble(words.cannotRead, words.chooseAgain, fix: ("apps", shared.chooseApps))
    }
  }

  mutating func notSetUp(_ missing: LockState.Missing) {
    switch missing {
    case .access:
      trouble(words.accessIsOff, words.wontLock(now.lock.apps), fix: ("access", words.turnOnAccess))
    case .apps:
      headline(words.noApps, words.nothingLocks)
      parts.append(.button(button("apps", shared.chooseApps)))
      comingUp(locking: false)
    case .times:
      headline(words.noTimes, words.nothingLocks, words.chooseWhen)
      parts.append(.button(button("times", words.setTimes)))
      comingUp(locking: false)
    }
  }

  private mutating func trouble(
    _ above: Phrase, _ below: Phrase, fix: (id: String, label: Phrase)
  ) {
    headline(above, words.lockingIsOff, below)
    parts.append(.button(button(fix.id, fix.label)))
    comingUp(locking: false)
  }

  /// Apps are open and should have been sooner.
  mutating func unlockedLate(at: Date, due: Date) {
    headline(words.unlockedNow, Phrase(now.clock(at)), words.shouldHaveUnlocked(now.clock(due)))
    parts.append(.heading(words.nextTime))
    parts.append(.words(words.eitherUnlocks(now.clock(due))))
    others = [PageButton("tell-us", words.tellUs, .outline)]
  }

  /// A lock that came late, never came, or ended late is said the morning after, asked or not.
  /// False when last night has nothing to own up to.
  mutating func lastNight() -> Bool {
    guard let record = now.nights.last, let planned = record.planned, planned.unlock <= now.now,
      now.now.timeIntervalSince(planned.unlock) < Numbers.lastNightNewsSeconds
    else { return false }
    if case .late(let minutes) = record.end {
      unlockedLate(
        at: planned.unlock.addingTimeInterval(Double(minutes) * 60), due: planned.unlock)
      return true
    }
    let locked = now.clock(planned.lock)
    switch record.start {
    case .late(let minutes):
      let at = planned.lock.addingTimeInterval(Double(minutes) * 60)
      headline(words.lockedLate, Phrase(now.clock(at)), words.minutesLate(minutes))
      parts.append(.heading(words.whatWeKnow))
      parts.append(.words(words.inUse(locked)))
    case .never:
      headline(words.lastNight, words.noLock, words.wereDue(locked))
    default: return false
    }
    others = [PageButton("tell-us", words.tellUs, .outline)]
    return true
  }
}
