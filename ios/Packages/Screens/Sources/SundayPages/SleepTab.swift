import Foundation
import Pages
import PlanEngine
import Promises
import Trials
import Words

/// The Sleep tab. No night is marked late, and no sleep number leads it.
public enum SleepPages {
  static func page(_ looking: Looking, _ words: SundayWords) -> Page {
    let now = looking.now
    var rows = [Row("plan", words.yourPlan, detail: next(looking, words))]
    // The first night isn't a change, and neither is keeping things as they were.
    let changes = now.planHistory.filter {
      switch $0.what {
      case .started, .kept: false
      default: true
      }
    }
    if looking.first, !looking.ready {
      rows.append(Row("how", words.howSleepWorks, detail: words.sevenStops))
    } else if let oldest = changes.map(\.at).min() {
      rows.append(
        Row(
          "so-far", words.soFar,
          detail: words.changes(changes.count, since: Format.month(oldest, in: now.calendar))))
    }
    var parts: [Part] = [.rows(rows)]
    var below: [Row] = []
    // Once apps are locked, a page shows no time but the lock and the unlock.
    if now.lock.isNight {
      below.append(Row("help", words.help))
    } else if looking.first, !looking.ready {
      parts.append(.card(Card(title: words.firstWeek, detail: words.nothingToCheck)))
      below.append(Row("help", words.help))
    } else {
      if !looking.quiet { parts += sleep(looking, words) }
      if let done = looking.reviewed {
        let day = Format.monthDay(now.date(of: done), in: now.calendar)
        below.append(Row("reviews", words.reviews, detail: words.lastReview(day)))
      } else {
        below.append(Row("reviews", words.reviews))
      }
      below += tests(looking, words)
      below.append(Row("today", words.whereTodayWent))
      below += lookingBack(looking, words)
      below.append(Row("notes", words.notes))
      below.append(Row("help", words.help))
    }
    if !below.isEmpty { parts.append(.rows(below)) }
    return Page(.sleep, .list, title: words.yourSleep, parts: parts, tab: .sleep)
  }

  /// The week as this tab says it, for the home screen. Nothing where it has no nights to show, and
  /// nothing once apps are locked.
  public static func week(_ now: Snapshot) -> [Part] {
    guard !now.lock.isNight else { return [] }
    let looking = Looking(now)
    return sleep(looking, SundayWords()).filter {
      if case .chart = $0 { return true }
      if case .words = $0 { return looking.now.facts.value(.sleepTracked, at: now.now) != false }
      return false
    }
  }

  /// Left out where nobody is offered one, unless there are some to look back on.
  private static func tests(_ looking: Looking, _ words: SundayWords) -> [Row] {
    let now = looking.now
    guard let trials = now.own.trials else { return [] }
    let around = Around(now)
    // While quiet, only ones there already are, to look back on.
    guard (around.hasPlaceForTests && !looking.quiet) || !trials.all.isEmpty else { return [] }
    var detail: Phrase? = looking.quiet ? nil : words.noneRunning
    if let trial = trials.running(around) {
      // One that starts tomorrow is on, and has no day yet.
      detail = trial.count(on: around.today, in: around.calendar).map { words.dayOf($0.day, $0.of) }
    }
    return [Row("tests", words.tenDayTests, detail: detail)]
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
    return words.nextName(next.line.kind, Format.time(time)).map(words.next)
  }

  /// What can be said about their nights: the week's, that they can't be seen, or nothing where
  /// sleep times stay hidden.
  private static func sleep(_ looking: Looking, _ words: SundayWords) -> [Part] {
    let now = looking.now
    if now.facts.value(.sleepTracked, at: now.now) == false {
      return [.words(words.cantSee), .note(words.needsWatch)]
    }
    let week = (-7..<0).map { now.night.adding($0, in: now.calendar) }
    let starts = (now.facts.value(.recentSleepStarts, at: now.now) ?? []).filter {
      week.contains($0.night)
    }
    guard !starts.isEmpty else { return [] }
    var parts: [Part] = []
    // Too few nights have no usual time.
    if starts.count >= 4 {
      parts.append(.words(words.fellAsleep(Format.time(middle(starts.map(\.time))))))
    }
    parts.append(.chart(looking.sleepChart(starts, words)))
    return parts
  }

  private static func middle(_ times: [TimeOfDay]) -> TimeOfDay {
    let sorted = times.map { ($0.minutes + 720) % 1440 }.sorted()
    let value = (sorted[(sorted.count - 1) / 2] + sorted[sorted.count / 2]) / 2
    return TimeOfDay(minutes: (value + 720) % 1440)
  }
}
