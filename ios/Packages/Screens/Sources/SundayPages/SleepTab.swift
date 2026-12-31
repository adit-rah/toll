import Foundation
import LearnPages
import Pages
import PlanEngine
import PlanPages
import Promises
import TrialPages
import Trials
import Words

/// The Sleep tab. No night is marked late, and no sleep number leads it.
public enum SleepPages {
  static func page(_ looking: Looking, _ words: SundayWords) -> Page {
    let now = looking.now
    // Once apps are locked, a page shows no time but the lock and the unlock.
    let night = now.lock.isNight
    let firstWeek = !night && looking.first && !looking.ready
    var lead: Phrase?
    var parts: [Part] = []
    var rows: [Row] = []
    if firstWeek {
      lead = words.firstWeek
    } else if !night, !looking.quiet {
      (lead, parts) = sleep(looking, words)
    }
    if !night, !firstWeek, !looking.quiet, let change = thisWeek(now) {
      rows.append(Row("change", words.thisWeeksChange, end: .opens(change.value)))
    }
    rows.append(Row("plan", words.yourPlan, end: .opens(next(looking, words))))
    if firstWeek {
      let pages = Learn.pageCount(now)
      rows.append(
        Row(
          "how", words.howSleepWorks, end: .opens(pages > 0 ? words.shortPages(pages) : nil)))
    } else if !night {
      rows += changesAndTests(looking, words)
      let done = looking.reviewed.map { Format.monthDay(now.date(of: $0), in: now.calendar) }
      rows.append(Row("reviews", words.reviews, end: .opens(done.map { Phrase($0) })))
      rows += lookingBack(looking, words)
    }
    rows.append(Row("help", words.help))
    parts.append(.rows(rows))
    return Page(.sleep, .list, title: words.yourSleep, lead: lead, parts: parts, tab: .sleep)
  }

  /// The week as this tab says it, for the home screen. Nothing where it has no nights to show, and
  /// nothing once apps are locked.
  public static func week(_ now: Snapshot) -> [Part] {
    guard !now.lock.isNight else { return [] }
    let (said, parts) = sleep(Looking(now), SundayWords())
    guard let said else { return parts.filter { if case .chart = $0 { true } else { false } } }
    let chart = parts.filter { if case .chart = $0 { true } else { false } }
    return [.words(said)] + chart
  }

  /// What's being tried now: the test that's on, or else the change they said yes to this week.
  static func thisWeek(_ now: Snapshot) -> (value: Phrase, opens: PageID)? {
    TenDays.thisWeek(now) ?? PlanGlance.thisWeek(now)
  }

  /// Where the tests are, with the plan's changes listed beside them. Left out where there's
  /// neither: nobody is offered a test and nothing has changed.
  static func changesPage(_ looking: Looking) -> PageID? {
    let now = looking.now
    if let trials = now.own.trials {
      // While quiet, only ones there already are, to look back on.
      if (Around(now).hasPlaceForTests && !looking.quiet) || !trials.all.isEmpty { return .tests }
    }
    return PlanGlance.changes(now).isEmpty ? nil : .planSoFar
  }

  private static func changesAndTests(_ looking: Looking, _ words: SundayWords) -> [Row] {
    guard changesPage(looking) != nil else { return [] }
    let count = PlanGlance.changes(looking.now).count
    let value = count > 0 ? Phrase("\(count)") : nil
    return [Row("changes", words.changesAndTests, end: .opens(value))]
  }

  /// Only what there is something in: the question after 4 weeks, week 12, and last month.
  private static func lookingBack(_ looking: Looking, _ words: SundayWords) -> [Row] {
    var rows: [Row] = []
    if looking.asksAfternoons, !looking.quiet { rows.append(Row("day-28", words.afternoons)) }
    if let found = looking.twelveWeeks, !looking.quiet {
      let title =
        found.change == .longer
        ? words.longer(found.after - found.before) : words.aboutTheSameSleep
      rows.append(Row("week-12", title))
    }
    if looking.month != nil, let name = looking.monthName {
      rows.append(Row("month", words.summary(name)))
    }
    return rows
  }

  private static func next(_ looking: Looking, _ words: SundayWords) -> Phrase? {
    let now = looking.now
    guard !now.lock.isNight, let next = now.tonight?.next(after: now.now), let time = next.line.time
    else {
      return nil
    }
    if looking.quiet, next.line.kind != .lock, next.line.kind != .unlock { return nil }
    // A lock that isn't coming isn't next.
    switch now.lock.state {
    case .notSetUp, .broken, .away, .paused, .skipped:
      if next.line.kind == .lock { return nil }
    default: break
    }
    return words.next(next.line.kind, Format.time(time))
  }

  /// What can be said about their nights: the week's, that they can't be seen, or nothing where
  /// sleep times stay hidden.
  private static func sleep(_ looking: Looking, _ words: SundayWords) -> (Phrase?, [Part]) {
    let now = looking.now
    if now.facts.value(.sleepTracked, at: now.now) == false {
      return (words.cantSee, [.note(words.needsWatch)])
    }
    let week = (-7..<0).map { now.night.adding($0, in: now.calendar) }
    let starts = (now.facts.value(.recentSleepStarts, at: now.now) ?? []).filter {
      week.contains($0.night)
    }
    guard !starts.isEmpty else { return (nil, []) }
    // Too few nights have no usual time.
    let said =
      starts.count >= 4 ? words.fellAsleep(Format.time(middle(starts.map(\.time)))) : nil
    let wakes = (now.facts.value(.recentWakeUps, at: now.now) ?? []).filter {
      week.contains($0.night)
    }
    return (
      said,
      [
        .chart(looking.sleepChart(starts, wakes: wakes, words)),
        .note(wakes.isEmpty ? words.dot : words.dotAndLine),
      ]
    )
  }

  private static func middle(_ times: [TimeOfDay]) -> TimeOfDay {
    let sorted = times.map { ($0.minutes + 720) % 1440 }.sorted()
    let value = (sorted[(sorted.count - 1) / 2] + sorted[sorted.count / 2]) / 2
    return TimeOfDay(minutes: (value + 720) % 1440)
  }
}
