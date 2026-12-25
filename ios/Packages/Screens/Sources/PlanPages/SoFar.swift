import Foundation
import Promises
import Words

/// "Your plan so far": what changed, when, and what they said.
enum SoFar {
  static func page(_ now: Snapshot, _ words: PlanPageWords) -> Page {
    let rows =
      now.lock.isNight
      ? []
      : now.planHistory.enumerated().compactMap { row($0.offset, $0.element, now, words) }
    let lead: Phrase? =
      if now.lock.isNight {
        words.hereInTheDay
      } else if rows.isEmpty {
        words.nothingChanged
      } else {
        nil
      }
    return Page(
      .planSoFar, .list, wayOut: .back, title: words.soFar, lead: lead,
      parts: rows.isEmpty ? [] : [.rows(rows)])
  }

  private static func row(
    _ index: Int, _ event: PlanEvent, _ now: Snapshot, _ words: PlanPageWords
  ) -> Row? {
    let day = Format.monthDay(event.at, in: now.calendar)
    func row(_ title: Phrase, _ said: Phrase) -> Row {
      Row("event-\(index)", title, detail: words.on(day, said), end: .nothing(nil))
    }
    switch event.what {
    case .started(let lock): return row(words.firstNight, words.lockAt(Format.time(lock)))
    case .changed(let change):
      return words.changed(change, in: now.calendar).map { row($0, words.youSaidYes) }
    case .kept(let change):
      // One night's "no" isn't a change to the plan.
      return change.isTonightOnly ? nil : row(words.keptYourTimes, words.youSaidKeep)
    case .byHand(let kind, let time):
      return row(words.byHand(kind, Format.time(time), now.name(of: kind, words)), words.youChose)
    case .added(let kind):
      return row(words.added(now.name(of: kind, words)), words.youAddedIt)
    case .removed(let kind):
      return row(words.takenOut(now.name(of: kind, words)), words.youTookItOut)
    case .situation(let situation, let on):
      return words.situation(situation).map { row($0, on ? words.started : words.ended) }
    }
  }
}
