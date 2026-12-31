import Foundation
import Pages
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
      // Only what really won't lock is said to.
      let still = now.lock.next.map { words.stillLocks(now.atWhen($0.starts)) }
      trouble(words.timesRefused, still ?? apps, fix: ("retry", words.tryAgain))
    case .filesUnusable:
      if case .refused(let why, _) = now.answer(.choose(AppChoice(data: Data([0]), count: 1))) {
        headline(words.cannotRead, words.lockingIsOff, words.refusal(why))
      } else {
        trouble(words.cannotRead, words.chooseAgain, fix: ("apps", shared.chooseApps))
      }
    }
  }

  mutating func notSetUp(_ missing: LockState.Missing) {
    switch missing {
    case .access:
      trouble(words.accessIsOff, words.wontLock(now.lock.apps), fix: ("access", words.turnOnAccess))
    case .apps:
      headline(words.noApps, words.nothingLocks)
      main = button("apps", shared.chooseApps)
      comingUp()
    case .times:
      headline(words.noTimes, words.nothingLocks, words.chooseWhen)
      main = button("times", words.setTimes)
      comingUp()
    }
  }

  private mutating func trouble(
    _ above: Phrase, _ below: Phrase, fix: (id: String, label: Phrase)
  ) {
    headline(above, words.lockingIsOff, below)
    main = button(fix.id, fix.label)
    comingUp()
  }

  /// Apps are open and should have been sooner.
  mutating func unlockedLate(at: Date, due: Date) {
    headline(words.unlockedNow, Phrase(now.clock(at)), words.shouldHaveUnlocked(now.clock(due)))
    parts.append(.heading(words.nextTime))
    parts.append(.words(words.eitherUnlocks(now.clock(due))))
    others = [PageButton("tell-us", words.tellUs, .outline)]
    ownsUp = true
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
    ownsUp = true
    return true
  }
}
