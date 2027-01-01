import Pages
import Promises
import Words

/// Asking for the calendar, and the days that start early. The offers that follow are the plan's own,
/// on the offer page.
public enum EarlyStarts: Feature {
  public static let pages: [PageID] = [.askCalendar, .startEarly, .startEarlyTimes]

  public struct State: Equatable, Sendable {
    /// The mornings ticked, by weekday.
    var mornings: Set<Int> = []
    var lock: TimeOfDay?
    var unlock: TimeOfDay?
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let words = EarlyStartWords()
    // Nothing here is for the night: it only says what the page was for.
    guard !now.lock.isNight else {
      return Page(
        id, .list, wayOut: .close, title: id == .askCalendar ? words.watch : words.whichDays)
    }
    switch id {
    case .askCalendar: return calendar(now, words)
    case .startEarlyTimes: return times(state, now, words)
    default: return days(state, now, words)
    }
  }

  private static func calendar(_ now: Snapshot, _ words: EarlyStartWords) -> Page {
    guard now.mayAskForCalendar else {
      return Page(.askCalendar, .list, wayOut: .close, title: words.watch)
    }
    return Page(
      .askCalendar, .view, wayOut: .close, title: words.watch, lead: words.wholeCalendar,
      main: PageButton("use", words.useCalendar, .main),
      others: [PageButton("no", words.shared.noThanks)])
  }

  private static func days(_ state: State, _ now: Snapshot, _ words: EarlyStartWords) -> Page {
    let choices = words.mornings.map { Choice("\($0.0)", $0.1) }
    let ticked = Set(state.mornings.map(String.init))
    let ready = !state.mornings.isEmpty && now.usual != nil
    return Page(
      .startEarly, .view, wayOut: .close, title: words.whichDays,
      parts: [
        .choices(id: "days", choices, chosen: ticked, many: true),
        .rows([Row("weekly", words.changesWeekly)]),
      ],
      main: ready ? PageButton("set", words.setThoseTimes, .main) : nil)
  }

  /// Both wheels start where those nights are now, so nothing here is worked out.
  private static func times(_ state: State, _ now: Snapshot, _ words: EarlyStartWords) -> Page {
    guard let held = chosen(state, now) else {
      return Page(.startEarlyTimes, .list, wayOut: .back, title: words.setThoseTimes)
    }
    return Page(
      .startEarlyTimes, .list, wayOut: .back, title: words.setThoseTimes,
      parts: [
        .heading(words.appsLock),
        .timePicker(id: "lock", name: words.appsLock, value: held.lock),
        .heading(words.appsUnlock),
        .timePicker(id: "unlock", name: words.appsUnlock, value: held.unlock),
      ],
      main: PageButton("save", words.shared.save, .main))
  }

  /// The times on the wheels: what they've turned to, or the first ticked night's own.
  private static func chosen(_ state: State, _ now: Snapshot) -> (
    lock: TimeOfDay, unlock: TimeOfDay
  )? {
    guard let first = state.mornings.min(), let held = now.hours(before: first) else { return nil }
    return (state.lock ?? held.lock, state.unlock ?? held.unlock)
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    guard !now.lock.isNight else { return [] }
    switch (page, input) {
    case (.askCalendar, .tap("use")): return now.mayAskForCalendar ? [.ask(.calendar)] : [.close]
    // With an early start to speak of, its times can be set by hand instead.
    case (.askCalendar, .tap("no")):
      return decline() + [now.hasAnEarlyStart ? .go(.startEarly) : .close]
    case (.askCalendar, .answered(.calendar, _)): return [.close]
    case (.startEarly, .choose("days", let id)):
      guard let morning = Int(id) else { return [] }
      state.mornings.formSymmetricDifference([morning])
      return []
    case (.startEarly, .tap("set")): return [.go(.startEarlyTimes)]
    case (.startEarly, .tap("weekly")): return [.go(.shifts)]
    case (.startEarlyTimes, .time("lock", let time)):
      state.lock = time
      return []
    case (.startEarlyTimes, .time("unlock", let time)):
      state.unlock = time
      return []
    case (.startEarlyTimes, .tap("save")): return save(state, now)
    default: return []
    }
  }

  private static func decline() -> [PageStep] {
    (try? OwnCommand(OwnState.calendarPart, true)).map { [.send(.own($0))] } ?? []
  }

  /// The ticked nights take the chosen times, and every other night stays as it is.
  private static func save(_ state: State, _ now: Snapshot) -> [PageStep] {
    guard var hours = now.usual, let held = chosen(state, now), held.lock != held.unlock else {
      return []
    }
    for morning in state.mornings {
      hours.byWeekday[now.evening(before: morning)] = .init(
        lock: held.lock, unlock: held.unlock, byHand: true)
    }
    return [.send(.plan(.lockTimes(hours))), .close]
  }
}
