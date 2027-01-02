import Foundation
import Pages
import Promises
import Words

/// Something big: which day, and what that night and morning will have. Every time on the page is
/// the plan's or the lock's.
public enum ComingUpDay: Feature {
  public static let pages: [PageID] = [.comingUp, .comingUpPick, .comingUpDay]

  public struct State: Equatable, Sendable {
    var day: Night?
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  /// Tomorrow until they choose.
  static func day(_ state: State, _ now: Snapshot) -> Night {
    state.day ?? now.facts.value(.comingUp, at: now.now)?.first
      ?? now.night.adding(1, in: now.calendar)
  }

  private static func noon(_ night: Night, _ now: Snapshot) -> Date {
    night.date(at: TimeOfDay(12), in: now.calendar) ?? now.now
  }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let words = EarlyStartWords()
    guard !now.lock.isNight else {
      return Page(id, .view, wayOut: .close, title: words.whatsComing, flow: .change)
    }
    switch id {
    case .comingUp:
      return Page(
        id, .view, wayOut: .back, title: words.whatsComing, lead: words.planStays,
        parts: [
          .choices(
            id: "kind", words.kinds.map { Choice($0.0, $0.1) }, chosen: [], many: false)
        ], flow: .change)
    case .comingUpPick:
      return Page(
        id, .view, wayOut: .back, title: words.whatsComing,
        parts: [
          .dayPicker(
            id: "day", name: words.changeTheDay, value: noon(day(state, now), now),
            from: noon(now.night.adding(1, in: now.calendar), now))
        ],
        main: PageButton("next", words.shared.next, .main), flow: .change)
    default: return lines(state, now, words)
    }
  }

  private static func lines(_ state: State, _ now: Snapshot, _ words: EarlyStartWords) -> Page {
    let big = day(state, now)
    let eve = big.adding(-1, in: now.calendar)
    let weekend = eve.isWeekend(in: now.calendar)
    let times = now.facts.value(.comingUpTimes, at: now.now)
    let title = Phrase(
      "\(Format.weekday(noon(big, now), in: now.calendar)), "
        + Format.monthDay(noon(big, now), in: now.calendar))

    var evening: [Row] = []
    if let tasks = weekend ? times?.weekendTasks : times?.tasks {
      evening.append(row("tasks", tasks, words.shared.writeTomorrowsTasks, words.halfHourEarlier))
    }
    if let lock = now.usual?.byWeekday[eve.weekday(in: now.calendar)]?.lock {
      evening.append(row("lock", lock, words.appsLockCount(now.lock.apps), words.usualTime))
    }
    var morning: [Row] = []
    let lines = weekend ? now.plan?.weekend ?? now.plan?.lines : now.plan?.lines
    if let alarm = lines?.first(where: { $0.kind == .alarm })?.time,
      let second = weekend ? times?.weekendSecondAlarm : times?.secondAlarm
    {
      morning = [
        row("alarm", alarm, words.alarm, nil),
        row("second", second, words.secondAlarm, words.toBeSafe),
      ]
    }

    var parts: [Part] = [.heading(words.untilThen), .words(words.usualPlanOnly)]
    if !evening.isEmpty {
      let name = Format.weekday(noon(eve, now), in: now.calendar)
      parts += [.heading(words.night(of: name)), .rows(evening)]
    }
    if !morning.isEmpty {
      let name = Format.weekday(noon(big, now), in: now.calendar)
      parts += [.heading(words.morning(of: name)), .rows(morning)]
    }
    parts.append(.rows([Row("change", words.changeTheDay)]))
    return Page(
      .comingUpDay, .view, wayOut: .back, title: title, parts: parts,
      main: PageButton("save", words.shared.save, .main),
      others: now.situation.contains(.somethingBig)
        ? [PageButton("back-to-normal", words.backToNormal, .quiet)] : [], flow: .change)
  }

  private static func row(_ id: String, _ time: TimeOfDay, _ name: Phrase, _ detail: Phrase?) -> Row
  {
    Row(id, time: Phrase(Format.time(time)), name, detail: detail, end: .nothing(nil))
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    guard !now.lock.isNight else { return [] }
    switch (page, input) {
    // Which kind it is changes nothing, so it isn't kept.
    case (.comingUp, .choose("kind", _)): return [.go(.comingUpPick)]
    case (.comingUpPick, .day("day", let date)):
      state.day = Night(containing: date, in: now.calendar)
      return []
    case (.comingUpPick, .tap("next")): return [.go(.comingUpDay)]
    case (.comingUpDay, .tap("change")): return [.go(.comingUpPick)]
    case (.comingUpDay, .tap("save")):
      let big = day(state, now)
      return [.send(.plan(.comingUp(first: big, last: big))), .close]
    case (.comingUpDay, .tap("back-to-normal")):
      return [.send(.plan(.set(.somethingBig, false))), .close]
    default: return []
    }
  }
}

extension PageID {
  public static let comingUp = PageID("something-big")
  static let comingUpPick = PageID("something-big-day")
  static let comingUpDay = PageID("something-big-plan")
}
