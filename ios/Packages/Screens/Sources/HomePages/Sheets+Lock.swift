import Foundation
import Promises
import Words

/// Locking now, the goodnight after it, and ending a lock made early.
extension TonightSheets {
  /// A page that only says how things stand, when what it was for no longer can be done.
  static func said(
    _ id: PageID, _ title: Phrase, _ lead: Phrase? = nil, _ words: TonightWords,
    wayOut: Page.WayOut? = .close
  ) -> Page {
    Page(
      id, .above, wayOut: wayOut, title: title, lead: lead,
      others: [PageButton("close", words.shared.close, .outline)])
  }

  /// Why locking now isn't offered, or nil when it is.
  static func noLockNow(_ id: PageID, _ now: Snapshot, _ words: TonightWords) -> Page? {
    switch now.lock.state {
    case .open where !now.lock.outlook.willLock:
      return said(id, words.nothingWillLock, nil, words)
    case .broken, .notSetUp: return said(id, words.lockingIsOff, nil, words)
    case .locked, .waiting:
      let lead = now.lock.span.map { words.theyUnlock(now.clock($0.unlock)) }
      return said(id, words.alreadyLocked, lead, words)
    case .unlocked: return said(id, words.notLocked, words.appsAreUnlocked, words)
    default:
      guard !now.mayLockNow else { return nil }
      guard let span = now.lock.span else { return said(id, words.nothingWillLock, nil, words) }
      return said(id, words.notYet, words.locksAt(now.clock(span.lock)), words)
    }
  }

  private static func unlockTime(_ now: Snapshot) -> String {
    now.lock.span.map { Format.moment($0.unlock, now: now.now, in: now.calendar) } ?? ""
  }

  static func lockNow(_ state: State, _ now: Snapshot, _ words: TonightWords) -> Page {
    if let no = noLockNow(.lockNow, now, words) { return no }
    let until = unlockTime(now)
    return Page(
      .lockNow, .whole, title: words.lockQuestion,
      parts: [
        .dragToLock(
          id: "drag", before: words.swipe(now.lock.apps, until: until), past: words.letGo)
      ],
      main: PageButton("lock", words.shared.lockAppsNow, .main, enabled: !state.justSent(now)),
      others: [PageButton("close", words.shared.notNow)])
  }

  static func sleepInDay(_ now: Snapshot, _ words: TonightWords) -> Page {
    if let no = noLockNow(.sleepInDay, now, words) { return no }
    let choices = [Choice("yes", words.shared.yes), Choice("no", words.shared.no)]
    return Page(
      .sleepInDay, .list, wayOut: .back, title: words.shared.sleepInDayQuestion,
      lead: words.wouldLock(unlockTime(now)),
      parts: [.choices(id: "sleep", choices, chosen: [], many: false)])
  }

  static func goodnight(_ state: State, _ now: Snapshot, _ words: TonightWords) -> Page {
    let close = Page.WayOut.anywhere(words.tapToClose)
    guard now.lock.isLocked, let span = now.lock.span else {
      // Nothing may say "locked" until the lock does.
      let why = now.refusal.map(words.refusal)
      let lead: Phrase =
        if case .unlocked = now.lock.state { words.appsAreUnlocked } else { words.arentLocked }
      return Page(
        .goodnight, .whole, wayOut: close, title: words.notLocked, lead: why ?? lead)
    }
    var parts: [Part] = []
    if case .locked(let locked) = now.lock.state, let until = locked.undoUntil, until > now.now,
      !state.undone
    {
      parts.append(.undo(id: "undo", words.undo, until: until))
    }
    return Page(
      .goodnight, .whole, wayOut: close, title: words.goodnight,
      lead: words.lockedUntil(now.clock(span.unlock)), parts: parts)
  }

  static func endEarly(_ state: State, _ now: Snapshot, _ words: TonightWords) -> Page {
    let keep = PageButton(
      "keep", words.shared.keepThemLocked, .main, enabled: !state.justSent(now))
    var choices = [Choice("urgent", words.shared.itsUrgent, detail: words.unlocksNow)]
    switch now.lock.state {
    case .waiting(let opens):
      return Page(
        .endEarly, .list, wayOut: .close, title: words.lockedEarly,
        parts: [.countdown(words.unlockIn, until: opens)], main: keep)
    case .locked(let locked):
      if now.usualAfterEarlyLock != nil {
        let label =
          locked.locksAgain.map { words.unlockUntil(now.clock($0)) } ?? words.unlockUntilLockTime
        let unlock = Choice("unlock", label, detail: words.afterAMinute)
        choices.insert(unlock, at: 0)
      }
      let title =
        locked.early
        ? words.lockedEarly : words.lockedUntil(now.clock(now.lock.span?.unlock ?? now.now))
      return Page(
        .endEarly, .list, wayOut: .close, title: title,
        parts: [.choices(id: "end", choices, chosen: [], many: false)], main: keep)
    default:
      return said(.endEarly, words.notLocked, words.arentLocked, words)
    }
  }
}
