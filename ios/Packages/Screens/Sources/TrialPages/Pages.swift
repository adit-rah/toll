import Foundation
import Promises
import Trials
import Words

extension TenDays {
  // MARK: Starting

  static var invitation: Page {
    Page(
      .testInvitation, .whole, title: words.tryOne, lead: words.howItGoes,
      main: PageButton("choose", words.chooseAHabit, .main),
      others: [PageButton("not-now", shared.notNow)])
  }

  static func choose(_ habits: [Habit], _ id: PageID, _ now: Now) -> Page {
    var choices = habits.map { habit in
      let time = habit.time(lock: now.around.lock, coffee: now.coffee)
      return Choice(habit.rawValue, words.asked(Change(habit, at: time)))
    }
    let first = id == .testChoose
    if first {
      choices += [Choice("else", words.somethingElse), Choice("unsure", words.dontKnow)]
    }
    return Page(
      id, .above, wayOut: .back, title: first ? words.whatKeepsYouUp : words.chooseToTest,
      parts: [.choices(id: "habit", choices, chosen: [], many: false)])
  }

  static func begin(_ change: Change) -> Page {
    Page(
      .testStart, .above, wayOut: .close, title: words.yourTest(Pair(change, nil)),
      lead: words.someOfEach(change),
      main: PageButton("start", words.startTheTest, .main))
  }

  // MARK: The days

  static func running(_ now: Now) -> Page? {
    guard let trial = now.newest, let day = now.resultsDay else { return nil }
    let said =
      trial.until == nil
      ? (title: words.resultsOn(day), lead: words.staysHidden) : waiting(trial, now)
    return Page(
      .testRunning, .above, title: said.title, lead: said.lead,
      main: PageButton("done", words.keepGoing, .main),
      others: [PageButton("end", words.endTheTest, .outline)])
  }

  static func today(_ now: Now) -> Page? {
    guard now.stage == .running, let trial = now.newest else { return nil }
    let paused = trial.until != nil && now.onABreak
    let count = trial.count(on: now.around.today, in: now.around.calendar)
    let leftOut = trial.leftOut.contains(now.around.today)
    let today = now.trials.today(now.around)
    let lead: Phrase? =
      if paused || leftOut {
        nil
      } else if trial.until == nil {
        count.map { words.dayOf($0.day, $0.of, trial.pair) }
      } else {
        count.map { words.dayOf($0.day, trial.pair, looking: now.daysToLook(trial)) }
      }
    return Page(
      .testToday, .above,
      title: paused ? words.paused : today.map(words.today) ?? words.ordinaryDay, lead: lead,
      main: PageButton("done", shared.ok, .main),
      others: leftOut || paused ? [] : [PageButton("leave-out", words.leaveTodayOut, .outline)])
  }

  static func ended(_ now: Now) -> Page? {
    guard let trial = now.newest, trial.ended == .byThem else { return nil }
    let nights = trial.sleeps.count
    return Page(
      .testEnded, .above, title: words.youEnded, lead: nights == 0 ? nil : words.saved(nights),
      main: PageButton("done", shared.close, .main),
      others: now.mayStart ? [PageButton("again", words.startAgain, .outline)] : [])
  }

  // MARK: The nights

  static func ready(_ now: Now) -> Page? {
    guard let results = now.results, let trial = now.newest else { return nil }
    let answered = trial.until != nil
    return Page(
      .testReady, .whole, title: said(trial, results),
      main: PageButton("see", answered ? words.seeTheAnswer : words.seeYourNights, .main),
      others: [PageButton("done", answered ? words.seeItLater : words.seeThemLater)])
  }

  /// That there's something to see, in the words of its kind of test.
  private static func said(_ trial: Trial, _ results: Results) -> Phrase {
    guard let verdict = trial.until?.verdict else { return words.ready(results.nights) }
    return verdict.kind == .noClearAnswer ? words.over(trial.pair) : words.hasAnswer(trial.pair)
  }

  static func nights(_ now: Now) -> Page? {
    guard let results = now.results else { return nil }
    let verdict = now.newest?.until?.verdict
    let answer = verdict.map { words.answer($0, results.first.change) }
    let two = results.second.change != nil
    return Page(
      .testNights, .list, wayOut: .close, title: answer?.title ?? words.sideBySide(results.nights),
      lead: answer.map(\.lead) ?? words.noCause(results.nights),
      parts: [
        .chart(chart(results)), .words(two ? words.worthKeeping : words.worthKeepingOne),
      ],
      main: PageButton("keep", words.chooseWhatToKeep, .main))
  }

  static func chart(_ results: Results) -> Chart {
    func marks(_ side: Results.Side, second: Bool) -> [Chart.Mark] {
      side.nights.map { Chart.Mark(nil, from: $0.time.minutesAfterNoon, second: second) }
    }
    let marks = marks(results.first, second: false) + marks(results.second, second: true)
    let times = marks.compactMap(\.from)
    let from = (times.min() ?? 0) / 60
    let to = ((times.max() ?? 0) + 59) / 60
    // One line an hour, or fewer where the nights are far apart.
    let apart = max(1, (to - from + 3) / 4)
    let lines = stride(from: from, through: max(to, from + 1), by: apart).map {
      Chart.Line(at: $0 * 60, Format.time(TimeOfDay(minutes: $0 * 60 + 720), .short).phrase)
    }
    return Chart(
      .dots, marks: marks, lines: lines, spoken: words.heard(results),
      series: [results.first, results.second].map {
        Chart.Series(
          words.series($0.change), average: $0.middle.minutesAfterNoon,
          value: Format.time($0.middle).phrase)
      })
  }

  static func keep(_ now: Now) -> Page? {
    guard now.stage == .ready, let pair = now.newest?.pair else { return nil }
    let two = pair.second != nil
    var choices = pair.changes.map {
      Choice(
        $0.habit.rawValue, words.rule($0), detail: $0.habit.line == nil ? nil : words.shownOnHome)
    }
    // A test is one change now, so two can't be tried again together.
    if now.mayStart, !two { choices.append(Choice("more", words.tryItAgain)) }
    choices.append(Choice("none", two ? words.neither : words.nothing))
    return Page(
      .testKeep, .above, wayOut: .back, title: words.whatToKeep,
      parts: [.choices(id: "keep", choices, chosen: [], many: false)])
  }

  // MARK: All of them

  static func shelf(_ id: PageID, _ now: Now) -> Page {
    var parts: [Part] = []
    if let trial = now.newest, let row = open(trial, now) { parts.append(.rows([row])) }
    let finished = now.trials.finished
    if !finished.isEmpty {
      parts.append(.heading(words.finished))
      parts.append(
        .rows(
          finished.enumerated().map { place, one in
            Row(
              "finished-\(place)", words.rule(one.change),
              detail: one.kept ? words.keptThis : words.notForYou, end: .nothing(nil))
          }))
    }
    // Without nights there's nothing to start and nothing to show, so the page says what's missing.
    let sees = !parts.isEmpty || !now.around.seesNoNights
    if !sees { parts.append(.note(shared.needsWatch)) }
    let starts = now.mayStart && now.stage != .ready
    return Page(
      id, .list, wayOut: id == .tests ? .back : .close, title: words.yourTests,
      lead: sees ? nil : shared.cantSeeSleep, parts: parts,
      main: starts ? PageButton("new", words.startANew, .main) : nil)
  }

  /// The one that's on, or that nobody has decided about.
  private static func open(_ trial: Trial, _ now: Now) -> Row? {
    let title = words.title(trial.pair)
    switch now.stage {
    case .waiting, .running:
      guard let day = now.resultsDay else { return nil }
      if trial.until != nil { return Row("running", title, detail: standing(trial, now)) }
      let count = trial.count(on: now.around.today, in: now.around.calendar)
      let detail =
        now.stage == .running
        ? count.map { words.dayOf($0.day, $0.of, results: day) } : nil
      return Row("running", title, detail: detail ?? words.resultsOn(day))
    case .ready:
      return now.results.map { Row("ready", title, detail: said(trial, $0)) }
    case .tooFew:
      let nights = trial.sleeps.count
      return Row(
        "too-few", title, detail: nights == 0 ? nil : words.saved(nights), end: .nothing(nil))
    case nil: return nil
    }
  }
}
