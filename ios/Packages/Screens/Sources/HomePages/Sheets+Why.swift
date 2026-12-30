import Foundation
import Pages
import Promises
import Words

/// "Tonight": what will happen, and why. The one place that explains an odd night.
extension TonightSheets {
  static func why(_ state: State, _ now: Snapshot, _ words: TonightWords) -> Page {
    switch now.lock.state {
    case .broken, .notSetUp: return said(.tonightWhy, words.lockingIsOff, nil, words)
    case .paused:
      return said(.tonightWhy, words.noLockTonight, whyPaused(now, words), words)
    case .away: return said(.tonightWhy, words.onlyHome, nil, words)
    case .open where !now.lock.outlook.willLock:
      return said(.tonightWhy, words.nothingWillLock, nil, words)
    default: break
    }
    // With a daytime lock on, "your usual wake-up time" would be about the wrong lock.
    if let shut = now.stillShut {
      return said(
        .tonightWhy, words.appsAreLocked,
        words.staysShut(shut.names, until: now.when(shut.until)), words)
    }
    let night = now.lock.isNight
    let skipped = now.lock.state == .skipped
    var rows: [Row] = []
    if skipped {
      let next = now.lock.next.map { words.nextLockAt(now.atWhen($0.starts)) }
      rows.append(fact("skipped", nil, words.noLockTonight, next))
    } else if !night, let span = now.lock.span {
      rows.append(
        fact("lock", now.clock(span.lock), words.appsLock(now.lock.apps), reason(now, words)))
    }
    if !skipped, let span = now.lock.span {
      rows.append(unlockRow(span, now, words))
    }
    if !night, now.lock.tonight != nil, let next = now.nextUsualLock(after: now.lockNight) {
      let day = Format.weekday(next, in: now.calendar)
      rows.append(fact("next", day, words.backTo(now.clock(next)), words.usualLockTime))
    }
    var main: PageButton?
    var others: [PageButton] = []
    if !night || now.lock.state == .due {
      if now.lock.tonight != nil, now.after(.useUsualTonight) != nil {
        main = PageButton("usual", words.useUsual, .main, enabled: !state.justSent(now))
      }
      if !skipped, !night {
        others = [PageButton("later-or-skip", words.laterOrSkip, .outline)]
      }
    }
    return Page(
      .tonightWhy, .list, wayOut: .close, title: words.shared.tonight, lead: words.whatHappens,
      parts: rows.isEmpty ? [] : [.rows(rows)], main: main, others: others)
  }

  private static func fact(_ id: String, _ time: String?, _ name: Phrase, _ why: Phrase?) -> Row {
    Row(id, time: time.map { Phrase($0) }, name, detail: why, end: .nothing(nil))
  }

  private static func unlockRow(_ span: Span, _ now: Snapshot, _ words: TonightWords) -> Row {
    let night = Night(containing: span.lock, in: now.calendar)
    let alarm = now.ring(after: night) == span.unlock
    var why = words.usualWaking
    if case .earlyStart = now.tonight?.change,
      let first = now.facts.value(.firstStartTomorrow, at: now.now)
    {
      why = words.haveSomething(Format.time(first))
    }
    return fact(
      "unlock", now.clock(span.unlock), alarm ? words.alarmAndUnlock : words.appsUnlock, why)
  }

  /// Why tonight locks when it does.
  private static func reason(_ now: Snapshot, _ words: TonightWords) -> Phrase {
    switch now.lock.tonight {
    case .later: words.chosenLater
    case .byHand: words.youLockedEarly
    case .turnIn(let friend): words.turningIn(now.friends.first { $0.id == friend }?.name)
    case .planned:
      switch now.tonight?.change {
      case .earlyStart: words.forEarlyStart
      case .lateEvent: words.forLateEvent
      case .clocksChange: words.forClocks
      default: words.changedTonight
      }
    case .skipped, nil: words.usualLockTime
    }
  }
}
