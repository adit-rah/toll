import Foundation
import Pages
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
      .planSoFar, rows.isEmpty ? .view : .list, wayOut: .back, title: words.soFar, lead: lead,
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
      return words.changed(change, in: now.calendar).map {
        row($0, words.said(event.why, about: change, in: now.calendar) ?? words.youSaidYes)
      }
    case .kept(let change):
      // One night's "no" isn't a change to the plan.
      let title = event.after.map { words.kept(Format.time($0)) } ?? words.keptYourTimes
      return change.isTonightOnly ? nil : row(title, words.youSaidKeep)
    case .byHand(let kind, let time):
      return row(words.byHand(kind, Format.time(time), now.name(of: kind, words)), words.youChose)
    case .added(let kind):
      // Coffee's answer is the one that names its own time.
      if kind == .lastCoffee, event.why == .answered(.coffee), let time = event.after {
        return row(words.byHand(kind, Format.time(time), words.shared.lastCoffee), words.afewCups)
      }
      return row(
        words.added(now.name(of: kind, words)), words.why(event.why) ?? words.youAddedIt)
    case .removed(let kind):
      return row(
        words.takenOut(now.name(of: kind, words)), words.why(event.why) ?? words.youTookItOut)
    case .situation(let situation, let on):
      return words.situation(situation).map { row($0, on ? words.started : words.ended) }
    }
  }
}
