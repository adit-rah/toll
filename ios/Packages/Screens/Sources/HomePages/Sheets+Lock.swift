import Foundation
import Pages
import Promises
import SetupPages
import Words

/// Locking now, the goodnight after it, and ending a lock made early.
extension TonightSheets {
  /// A page that only says how things stand, when what it was for no longer can be done.
  static func said(
    _ id: PageID, _ title: Phrase, _ lead: Phrase? = nil, _ words: TonightWords,
    wayOut: Page.WayOut? = .close
  ) -> Page {
    Page(
      id, .view, wayOut: wayOut, title: title, lead: lead,
      others: [PageButton("close", words.shared.close, .quiet)])
  }

  /// What a page says under "No lock tonight" while the lock is paused.
  static func whyPaused(_ now: Snapshot, _ words: TonightWords) -> Phrase {
    Setup.holdsLock(now) ? words.shared.setupIsntFinished : words.paused
  }

  /// Why locking now isn't offered, or nil when it is.
  static func noLockNow(_ id: PageID, _ now: Snapshot, _ words: TonightWords) -> Page? {
    switch now.lock.state {
    case .broken, .notSetUp: return said(id, words.lockingIsOff, nil, words)
    case .paused where Setup.holdsLock(now):
      return said(id, words.noLockTonight, whyPaused(now, words), words)
    case .locked, .waiting:
      let lead = now.lock.span.map { words.theyUnlock(now.clock($0.unlock)) }
      return said(id, words.alreadyLocked, lead, words)
    case .unlocked: return said(id, words.notLocked, words.appsAreUnlocked, words)
    default:
      switch now.answer(.lockNow(from: .app)) {
      case .refused(.tooEarly, _): return said(id, words.notYet, words.lockFrom, words)
      case .refused(let why, _): return said(id, words.notYet, words.refusal(why), words)
      case let answer where answer.status.isLocked: return nil
      default:
        if case .paused = now.lock.state {
          return said(id, words.noLockTonight, words.paused, words)
        }
        let next = now.lock.next.map { now.atWhen($0.starts) }
        let lead =
          now.isNearlyUnlock ? words.nearlyUnlock(next: next) : next.map(words.nextLockAt)
        return said(id, words.notYet, lead, words)
      }
    }
  }

  private static func unlockTime(_ now: Snapshot) -> String {
    (now.lockNowWould ?? now.lock.span).map {
      Format.moment($0.unlock, now: now.now, in: now.calendar)
    } ?? ""
  }

  static func lockNow(_ state: State, _ now: Snapshot, _ words: TonightWords) -> Page {
    if let no = noLockNow(.lockNow, now, words) { return no }
    return Page(
      .lockNow, .view, wayOut: .back, title: words.lockQuestion,
      lead: words.count(now.lock.apps, until: unlockTime(now)),
      main: PageButton("lock", words.shared.lockAppsNow, .main, enabled: !state.justSent(now)),
      skyLight: .standing(Numbers.lightOverLockNow))
  }

  static func sleepInDay(_ now: Snapshot, _ words: TonightWords) -> Page {
    if let no = noLockNow(.sleepInDay, now, words) { return no }
    let choices = [Choice("yes", words.shared.yes), Choice("no", words.shared.no)]
    return Page(
      .sleepInDay, .view, wayOut: .back, title: words.shared.sleepInDayQuestion,
      lead: words.wouldLock(unlockTime(now)),
      parts: [.choices(id: "sleep", choices, chosen: [], many: false)])
  }

  static func goodnight(_ state: State, _ now: Snapshot, _ words: TonightWords) -> Page {
    let close = Page.WayOut.anywhere(words.tapToClose)
    if now.lock.isLocked, now.lock.span == nil {
      return Page(
        .goodnight, .view, wayOut: close, title: words.appsAreLocked,
        lead: words.cannotReadLock)
    }
    guard now.lock.isLocked, let span = now.lock.span else {
      // Nothing may say "locked" until the lock does.
      let why = now.refusal.map(words.refusal)
      let lead: Phrase =
        if case .unlocked = now.lock.state { words.appsAreUnlocked } else { words.arentLocked }
      return Page(
        .goodnight, .view, wayOut: close, title: words.notLocked, lead: why ?? lead)
    }
    var parts: [Part] = []
    if case .locked(let locked) = now.lock.state, let until = locked.undoUntil, until > now.now,
      !state.undone
    {
      parts.append(.undo(id: "undo", words.undo, until: until))
    }
    return Page(
      .goodnight, .view, wayOut: close, title: words.goodnight,
      lead: words.lockedUntil(now.clock(span.unlock)), parts: parts, skyLight: .byTheClock)
  }

  static func endEarly(_ state: State, _ now: Snapshot, _ words: TonightWords) -> Page {
    let keep = PageButton(
      "keep", words.shared.keepThemLocked, .main, enabled: !state.justSent(now))
    var choices = [Choice("urgent", words.shared.itsUrgent, detail: words.unlocksNow)]
    switch now.lock.state {
    case .waiting(let opens):
      return Page(
        .endEarly, .view, wayOut: .close, title: words.lockedEarly,
        parts: [.countdown(words.unlockIn, until: opens)], main: keep)
    case .locked(let locked):
      if let again = now.locksAgainIfEnded {
        let label = words.unlockUntil(now.when(again))
        choices.insert(Choice("unlock", label, detail: words.afterAMinute), at: 0)
      }
      let until = now.lock.span.map { words.lockedUntil(now.clock($0.unlock)) }
      let title = locked.early ? words.lockedEarly : until ?? words.appsAreLocked
      return Page(
        .endEarly, .view, wayOut: .close, title: title,
        parts: [.choices(id: "end", choices, chosen: [], many: false)], main: keep)
    default:
      return said(.endEarly, words.notLocked, words.arentLocked, words)
    }
  }
}
