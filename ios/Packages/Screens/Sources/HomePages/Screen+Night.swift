import Foundation
import Pages
import Promises

/// From the lock to the unlock: two things to do, both low, and no times to work out.
extension Screen {
  mutating func locked(_ locked: Locked) {
    // Apps are shut and nothing can say until when: the lock's file can't be read.
    let isLost = now.lock.span == nil
    let daytime = daytimeAlone
    if let daytime { daytimeHeadline(daytime) } else { lockedHeadline() }
    if daytime == nil { nightApps() }
    if let until = locked.undoUntil, until > now.now, !state.justSent("undo", now) {
      parts.append(.undo(id: "undo", words.undo, until: until))
    }
    waitingNote()
    // In the last hour "I’m up" takes the place of "Unlock my apps".
    var choices =
      locked.morning
      ? [] : [Choice("unlock", shared.unlockMyApps, detail: words.nowOrInAMinute)]
    // A daytime lock never offers help with sleep.
    if daytime == nil {
      let help = Choice("sleep-help", shared.iCantSleep, detail: shared.seeWhatCanHelp)
      choices.insert(help, at: 0)
    }
    if locked.morning, !state.justSent("im-up", now) {
      choices.append(Choice("im-up", words.imUp, detail: afterImUp))
    }
    parts.append(.choices(id: "night", choices, chosen: [], many: false))
    if isLost { chooseAppsAgain() }
  }

  /// The icons of what's shut, so nobody has to remember.
  private mutating func nightApps() {
    guard now.lock.apps > 0 else { return }
    let more = now.lock.apps - Numbers.appSquares
    parts.append(
      .appNames(
        shown: min(now.lock.apps, Numbers.appSquares),
        more: more > 0 ? words.andMore(more) : nil))
  }

  /// The daytime locks holding by themselves. Nil whenever the night's is on too: the night wins.
  private var daytimeAlone: [DaytimeOn]? {
    let on = now.lock.daytime.sorted { $0.until < $1.until }
    let alone = now.lock.isOnlyDaytime(usual: now.usual, at: now.now, in: now.calendar)
    return alone ? on : nil
  }

  private mutating func daytimeHeadline(_ on: [DaytimeOn]) {
    let lines = on.map { words.daytimeOn($0.name, until: now.clock($0.until)) }
    headline(words.yourApps, words.lockedValue, lines.first, locked: true)
    parts += lines.dropFirst().map { .note($0) }
  }

  /// What "I’m up" would really do: a daytime lock may be on, or come before tonight's.
  private var afterImUp: Phrase {
    guard let after = now.after(.imUp) else { return words.untilTonight }
    if let shut = Snapshot.shut(after) {
      return words.staysShut(shut.names, until: now.when(shut.until))
    }
    if let next = after.next, next.daytime != nil,
      next.starts.timeIntervalSince(now.now) < Numbers.soonSeconds
    {
      return words.untilLock(next.name, now.atWhen(next.starts))
    }
    return words.untilTonight
  }

  private mutating func chooseAppsAgain() {
    // Whatever is in it: only whether the lock takes a new choice.
    switch now.answer(.choose(AppChoice(data: Data([0]), count: 1))) {
    case .refused(let why, _): parts.append(.note(words.refusal(why)))
    default: main = button("apps", shared.chooseApps)
    }
  }

  mutating func waiting(_ opens: Date) {
    lockedHeadline()
    parts.append(.countdown(words.unlockIn, until: opens))
    waitingNote()
    main = button("keep", shared.keepThemLocked)
  }

  mutating func unlocked(_ again: Date) {
    if now.lock.hasNoTimerToLock {
      headline(words.yourApps, words.unlockedValue, words.openToLockAgain)
    } else if case .unlocked(locksAgain: nil, _) = now.lock.outlook {
      // "They stay open" only when nothing else is about to lock them.
      let soon = now.lock.next.flatMap {
        $0.starts.timeIntervalSince(now.now) < Numbers.soonSeconds ? $0 : nil
      }
      headline(
        words.yourApps, words.unlockedValue,
        soon.map { words.nextLockAt(now.atWhen($0.starts)) } ?? words.theyStayOpen)
    } else {
      headline(words.yourApps, words.unlockedValue)
      parts.append(.countdown(words.locksAgainIn, until: again))
    }
    waitingNote()
    main = button("again", words.lockThemAgain)
  }

  private mutating func lockedHeadline() {
    guard let span = now.lock.span else {
      headline(words.yourApps, words.lockedValue, words.cannotReadLock, locked: true)
      return
    }
    headline(
      shared.appsLockedUntil, Phrase(now.clock(span.unlock)), shared.callsStillWork,
      locked: true)
  }

  private mutating func waitingNote() {
    switch now.lock.waiting {
    case .newTimes:
      // With a daytime lock on, they start when it ends, which may be today.
      parts.append(
        .note(now.stillShut == nil ? words.newTimesTomorrow : words.newTimesAfterUnlock))
    case .pause: parts.append(.note(words.pauseAtUnlock))
    case nil: break
    }
  }
}
