import Foundation
import Promises

/// What the lock is doing. These come from the lock's answer alone, so they're right with no plan.
extension Recipe {
  static let lockState = [skipped, paused, away, cantSleep, justLocked, locked, unlocked]

  static let skipped = Recipe(
    "skipped", [.line], rank: .skipped, about: [.lockTime], off: .onlyiPhone,
    shows: { context in
      guard context.lock.state == .skipped, context.nextLockIsTomorrow else { return nil }
      return context.during(
        context.now, context.on(context.day, Numbers.sayTomorrowUntilHour))
    },
    words: { context in
      context.lock.span.map { (context.words.nextLock(context.clock($0.lock)), nil) }
    })

  static let paused = Recipe(
    "paused", [.line], rank: .paused, about: [.lockTime], off: .onlyiPhone,
    shows: { context in
      guard case .paused(_, let until) = context.lock.state else { return nil }
      return context.during(.distantPast, until ?? .distantFuture)
    },
    words: { context in
      // A weekday only names a day within the week, and not the day itself. With no such day, or no
      // end at all, it's only that it's paused.
      guard let until = context.pausedUntil, until.timeIntervalSince(context.now) < 6 * 86_400,
        context.now < context.calendar.startOfDay(for: until).addingTimeInterval(-3600)
      else { return (context.words.isPaused, nil) }
      let day = context.calendar.component(.weekday, from: until)
      return (context.words.pausedUntil(Words.weekday(day)), nil)
    },
    buttons: { [.say($0.words.turnOn, .lock(.resume))] })

  static let away = Recipe(
    "away", [.line], rank: .away, about: [.lockTime], off: .onlyiPhone,
    shows: { $0.lock.state == .away ? $0.forNow : nil },
    words: { ($0.words.onlyHome, nil) })

  /// Listed before "locked" and ranked with it: it takes that line's place for someone awake.
  static let cantSleep = Recipe(
    "cant-sleep", [.line], rank: .locked, about: [.health, .getUp], off: .onlyiPhone,
    picture: .dimmed,
    shows: { context in
      let isDaytime = context.lock.isOnlyDaytime(
        usual: context.snapshot.usual, at: context.now, in: context.calendar)
      guard context.lock.isLocked, !isDaytime, let span = context.lock.span else { return nil }
      let early = context.alarm(after: context.snapshot.night) ?? span.unlock
      return context.during(
        span.lock.addingTimeInterval(Double(Numbers.cantSleepAfterLockMinutes) * 60),
        min(early, span.unlock).addingTimeInterval(
          -Double(Numbers.cantSleepBeforeAlarmMinutes) * 60))
    },
    words: { ($0.words.cantSleep, $0.words.getUp) })

  static let justLocked = Recipe(
    "just-locked", [.line], rank: .locked, about: [.lockTime], off: .onlyiPhone,
    shows: { context in
      guard case .locked(let locked) = context.lock.state else { return nil }
      return context.during(locked.since, locked.undoUntil)
    },
    words: { context in
      context.lock.span.map { (context.words.lockedUntil(context.clock($0.unlock)), nil) }
    },
    buttons: { [.say($0.words.undo, .lock(.undo(from: .widget)))] })

  static let locked = Recipe(
    "locked", [.line], rank: .locked, about: [.lockTime], off: .onlyiPhone,
    shows: { context in
      guard context.lock.isLocked else { return nil }
      return context.during(.distantPast, context.lock.span?.unlock)
    },
    words: { context in
      context.lock.span.map { (context.words.lockedUntil(context.clock($0.unlock)), nil) }
    })

  static let unlocked = Recipe(
    "unlocked", [.line], rank: .unlocked, about: [.lockTime], off: .onlyiPhone,
    shows: { context in
      guard case .unlocked(_, let again) = context.lock.state else { return nil }
      // With no timer, apps stay open past that time, and the line stays true with them.
      let until = context.lock.hasNoTimerToLock ? context.lock.span?.unlock : again
      return context.during(.distantPast, until ?? .distantFuture)
    },
    words: { context in
      guard case .unlocked(_, let again) = context.lock.state else { return nil }
      let at = context.clock(again)
      return context.lock.hasNoTimerToLock
        ? (context.words.unlocked, context.words.openToLock(at))
        : (context.words.unlockedUntil(at), nil)
    })
}

extension Context {
  var pausedUntil: Date? {
    if case .paused(_, let until) = lock.state { until } else { nil }
  }

  var nextLockIsTomorrow: Bool {
    guard let span = lock.span, hour >= 12 else { return false }
    return Night(containing: span.lock, in: calendar) == snapshot.night.adding(1, in: calendar)
  }
}
