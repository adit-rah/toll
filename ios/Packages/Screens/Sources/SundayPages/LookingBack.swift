import Foundation
import Pages
import PlanEngine
import Promises
import Words

/// Looking back further than a week: day 28, a month, and 12 weeks. No sleep number is on any of
/// them before week 12.
enum LookingBackPages {
  static func dayTwentyEight(_ looking: Looking, _ words: SundayWords) -> Page {
    guard looking.asksAfternoons else { return ReviewPages.nothing(.dayTwentyEight, words) }
    var parts: [Part] = sentences(looking.fourWeeks, words).map { .words($0) }
    parts.append(
      .choices(
        id: "afternoons",
        [
          Choice("awake", words.moreAwake), Choice("same", words.sameFeeling),
          Choice("tired", words.moreTired),
        ], chosen: [], many: false))
    return Page(
      .dayTwentyEight, .view, wayOut: .close, title: words.afternoons, lead: words.aMonthAgo,
      parts: parts)
  }

  static func month(_ looking: Looking, _ words: SundayWords) -> Page {
    guard let month = looking.month, let name = looking.monthName else {
      return ReviewPages.nothing(.month, words)
    }
    var said = sentences(month, words)
    if month.ill > 0, !looking.quiet { said.append(words.wasIll(month.ill)) }
    guard !said.isEmpty else { return ReviewPages.nothing(.month, words) }
    return Page(
      .month, .list, wayOut: .back, title: Phrase(name), lead: said.first,
      parts: said.dropFirst().map { .words($0) },
      main: PageButton("close", words.shared.close, .main))
  }

  static func weekTwelve(_ looking: Looking, _ words: SundayWords) -> Page {
    guard let found = looking.twelveWeeks else { return ReviewPages.nothing(.weekTwelve, words) }
    let keep = found.change == .longer ? PageButton.Kind.main : .quiet
    let buttons = [
      PageButton("keep", words.keepMyPlan, keep),
      PageButton("change", words.changeSomething, .quiet),
    ]
    guard found.change == .longer else {
      return Page(
        .weekTwelve, .view, wayOut: .close, title: words.aboutTheSameSleep,
        lead: words.compared, others: buttons)
    }
    let times: [Row] = [
      Row(
        "before", words.before,
        end: .nothing(Format.length(minutes: found.before))),
      Row("after", words.lastTwelve, end: .nothing(Format.length(minutes: found.after))),
    ]
    return Page(
      .weekTwelve, .view, wayOut: .close, title: words.longer(found.after - found.before),
      parts: [.rows(times), .words(words.notSure)], main: buttons[0], others: [buttons[1]])
  }

  /// What the lock did, said only if it went well, and where its time is.
  private static func sentences(_ month: Month, _ words: SundayWords) -> [Phrase] {
    var said: [Phrase] = []
    if month.lockWentWell { said.append(words.lockedOn(month.locked, of: month.known)) }
    if let was = month.lockWas, let lock = month.lockIs {
      said.append(
        was == lock
          ? words.lockStayed(Format.time(lock))
          : words.lockMovedFrom(Format.time(was), to: Format.time(lock)))
    }
    return said
  }
}
