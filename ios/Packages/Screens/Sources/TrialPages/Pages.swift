import Foundation
import Pages
import PlanPages
import Promises
import Trials
import Words

extension TenDays {
  // MARK: Starting

  static var invitation: Page {
    Page(
      .testInvitation, .view, title: words.tryTwo, lead: words.howItGoes,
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
      id, .view, wayOut: .back, title: first ? words.whatKeepsYouUp : words.chooseToTest,
      parts: [.choices(id: "habit", choices, chosen: [], many: false)])
  }

  static func begin(_ pair: Pair) -> Page {
    Page(
      .testStart, .view, wayOut: .close, title: words.yourTest(pair),
      lead: words.fiveOfEach(pair), main: PageButton("start", words.startTheTest, .main))
  }

  // MARK: The days

  static func running(_ now: Now, asking: Bool = false) -> Page? {
    guard let day = now.resultsDay else { return nil }
    if asking {
      return Page(
        .testRunning, .view, title: words.endTheTestAsked,
        main: PageButton("done", words.keepGoing, .main),
        others: [PageButton("end-now", words.endTheTest, .quiet)])
    }
    return Page(
      .testRunning, .view, wayOut: .back, title: words.resultsTitle(day), lead: words.staysHidden,
      main: PageButton("done", words.keepGoing, .main),
      others: [PageButton("end", words.endTheTest, .quiet)])
  }

  static func today(_ now: Now) -> Page? {
    guard now.stage == .running, let trial = now.newest,
      let count = trial.count(on: now.around.today, in: now.around.calendar)
    else { return nil }
    let today = now.trials.today(now.around)
    let leftOut = trial.leftOut.contains(now.around.today)
    return Page(
      .testToday, .view, title: today.map(words.today) ?? words.ordinaryDay,
      lead: leftOut ? nil : words.dayOf(count.day, count.of, trial.pair),
      main: PageButton("done", shared.ok, .main),
      others: leftOut ? [] : [PageButton("leave-out", words.leaveTodayOut, .quiet)])
  }

  static func ended(_ now: Now) -> Page? {
    guard let trial = now.newest, trial.ended == .byThem else { return nil }
    let nights = trial.sleeps.count
    return Page(
      .testEnded, .view, title: words.youEnded, lead: nights == 0 ? nil : words.saved(nights),
      main: PageButton("done", shared.close, .main),
      others: now.mayStart ? [PageButton("again", words.startAgain, .quiet)] : [])
  }

  // MARK: The nights

  static func ready(_ now: Now) -> Page? {
    now.results.map {
      Page(
        .testReady, .view, title: words.ready($0.nights),
        main: PageButton("see", words.seeYourNights, .main),
        others: [PageButton("done", words.seeThemLater)])
    }
  }

  static func nights(_ now: Now) -> Page? {
    guard let results = now.results else { return nil }
    let two = results.second.change != nil
    return Page(
      .testNights, .list, wayOut: .close, title: words.sideBySide(results.nights),
      lead: words.noCause(results.nights),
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
    if now.mayStart { choices.append(Choice("more", two ? words.tryBoth : words.tryItAgain)) }
    choices.append(Choice("none", two ? words.neither : words.nothing))
    return Page(
      .testKeep, .view, wayOut: .back, title: words.whatToKeep,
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
    // The plan's own changes are listed with the tests.
    if !now.snapshot.lock.isNight, let row = PlanGlance.soFar(now.snapshot) {
      parts.insert(.rows([row]), at: 0)
    }
    return Page(
      id, sees ? .list : .view, wayOut: id == .tests ? .back : .close,
      title: id == .tests ? words.changesAndTests : words.yourTests,
      lead: sees ? nil : shared.cantSeeSleep, parts: parts,
      main: starts ? PageButton("new", words.startANew, .main) : nil)
  }

  /// The test that's on, as the change being tried, and its page.
  public static func thisWeek(_ snapshot: Snapshot) -> (value: Phrase, opens: PageID)? {
    let now = Now(snapshot)
    guard now.around.health == .clear, now.stage == .running, let pair = now.newest?.pair else {
      return nil
    }
    return (pair.second == nil ? words.rule(pair.first) : words.title(pair), .testRunning)
  }

  /// The running test's row, for the home screen. One that runs until its answer is clear has no
  /// last day, so its row is its name alone.
  public static func homeRow(_ snapshot: Snapshot) -> Row? {
    let now = Now(snapshot)
    guard now.stage == .running || now.stage == .waiting,
      let row = now.newest.flatMap({ open($0, now) })
    else { return nil }
    guard now.newest?.until != nil else { return row }
    return Row(row.id, row.name)
  }

  /// The one that's on, or that nobody has decided about.
  private static func open(_ trial: Trial, _ now: Now) -> Row? {
    let title = words.title(trial.pair)
    switch now.stage {
    case .waiting:
      return now.resultsDay.map { Row("running", title, detail: words.resultsOn($0)) }
    case .running:
      let count = trial.count(on: now.around.today, in: now.around.calendar)
      return now.resultsDay.map { day in
        Row(
          "running", title,
          detail: count.map { words.dayOf($0.day, $0.of, results: day) } ?? words.resultsOn(day))
      }
    case .ready:
      return now.results.map { Row("ready", title, detail: words.ready($0.nights)) }
    case .tooFew:
      let nights = trial.sleeps.count
      return Row(
        "too-few", title, detail: nights == 0 ? nil : words.saved(nights), end: .nothing(nil))
    case nil: return nil
    }
  }
}
