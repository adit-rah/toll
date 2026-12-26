import Foundation
import Promises
import Words

/// The times someone sets for Ramadan. All four are theirs; none is worked out.
public enum RamadanTimes: Feature {
  public static let pages: [PageID] = [.ramadan, .ramadanTime, .ramadanDay]

  public enum Field: String, CaseIterable, Sendable {
    case suhoor, backToSleep, up, lock
  }

  public struct State: Equatable, Sendable {
    var day: Night?
    var times: [Field: TimeOfDay] = [:]
    var editing = Field.suhoor
  }

  /// What the wheels start at before anything is saved, as drawn.
  private static let drawnSuhoor = TimeOfDay(5, 10)
  private static let drawnBackToSleep = TimeOfDay(6, 15)
  private static let drawnUp = TimeOfDay(8, 30)
  private static let drawnLock = TimeOfDay(23, 30)

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  static func time(_ field: Field, _ state: State, _ now: Snapshot) -> TimeOfDay {
    if let chosen = state.times[field] { return chosen }
    let saved = now.facts.value(.ramadan, at: now.now)
    switch field {
    case .suhoor: return saved?.suhoor ?? drawnSuhoor
    case .backToSleep: return saved?.backToSleep ?? drawnBackToSleep
    case .up: return saved?.up ?? drawnUp
    case .lock:
      return saved?.lock ?? now.usual?.byWeekday[now.night.weekday(in: now.calendar)]?.lock
        ?? drawnLock
    }
  }

  static func firstDay(_ state: State, _ now: Snapshot) -> Night {
    state.day ?? now.facts.value(.ramadan, at: now.now)?.first ?? nextFirstDay(now)
  }

  /// The first of Ramadan by the calendar iPhone works out ahead, today or the next one.
  private static func nextFirstDay(_ now: Snapshot) -> Night {
    var islamic = Calendar(identifier: .islamicUmmAlQura)
    islamic.timeZone = now.calendar.timeZone
    var night = now.night
    for _ in 0..<400 {
      guard let noon = night.date(at: TimeOfDay(12), in: now.calendar) else { break }
      let parts = islamic.dateComponents([.month, .day], from: noon)
      if parts.month == 9, parts.day == 1 { return night }
      night = night.adding(1, in: now.calendar)
    }
    return now.night
  }

  /// Suhoor, back to sleep and up for the day come in that order.
  static func inOrder(_ state: State, _ now: Snapshot) -> Bool {
    let suhoor = time(.suhoor, state, now)
    func after(_ field: Field) -> Int {
      (time(field, state, now).minutes - suhoor.minutes + 1440) % 1440
    }
    return after(.backToSleep) > 0 && after(.up) > after(.backToSleep)
      && time(.lock, state, now) != suhoor
  }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let words = LifeChangeWords()
    guard !now.lock.isNight else {
      return Page(id, .list, wayOut: .close, title: words.ramadanTitle)
    }
    switch id {
    case .ramadanTime:
      let name = words.name(of: state.editing)
      return Page(
        id, .list, wayOut: .back, title: name,
        parts: [.timePicker(id: "time", name: name, value: time(state.editing, state, now))],
        main: PageButton("done", words.shared.done, .main))
    case .ramadanDay:
      let from = now.night.date(at: TimeOfDay(12), in: now.calendar) ?? now.now
      let day = firstDay(state, now).date(at: TimeOfDay(12), in: now.calendar) ?? from
      return Page(
        id, .list, wayOut: .back, title: words.firstDay,
        parts: [.dayPicker(id: "day", name: words.firstDay, value: day, from: from)],
        main: PageButton("done", words.shared.done, .main))
    default: return list(state, now, words)
    }
  }

  private static func list(_ state: State, _ now: Snapshot, _ words: LifeChangeWords) -> Page {
    let noon = firstDay(state, now).date(at: TimeOfDay(12), in: now.calendar) ?? now.now
    let date =
      "\(Format.weekday(noon, in: now.calendar)), \(Format.monthDay(noon, in: now.calendar))"
    let rows =
      [Row("day", words.firstDay, end: .opens(Phrase(date)))]
      + Field.allCases.filter { $0 != .lock || canLock(now) }.map { field in
        Row(
          field.rawValue, words.name(of: field),
          end: .opens(Phrase(Format.time(time(field, state, now)))))
      }
    return Page(
      .ramadan, .list, wayOut: .back, title: words.ramadanTitle, lead: words.ramadanLead,
      parts: [.rows(rows), .note(words.firstDayMayDiffer), .note(words.locksAgain)]
        + apps(now, words),
      main: inOrder(state, now) ? PageButton("save", words.shared.save, .main) : nil)
  }

  /// A time set here may be one that no lock is going to keep, and then no page gives it.
  private static func canLock(_ now: Snapshot) -> Bool {
    switch now.lock.state {
    case .notSetUp, .broken, .away, .skipped, .paused: false
    default: true
    }
  }

  /// The second lock has no apps of its own, so it takes the night's: these.
  private static func apps(_ now: Snapshot, _ words: LifeChangeWords) -> [Part] {
    let more = now.lock.apps - appSquares
    var parts: [Part] = [.heading(words.apps)]
    if now.lock.apps > 0 {
      parts.append(
        .appNames(
          shown: min(now.lock.apps, appSquares), more: more > 0 ? words.andMore(more) : nil))
    }
    parts.append(.button(PageButton("choose-apps", words.shared.chooseApps, .outline)))
    return parts
  }

  private static let appSquares = 4

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    guard !now.lock.isNight else { return [] }
    switch (page, input) {
    case (.ramadan, .tap("day")): return [.go(.ramadanDay)]
    case (.ramadan, .tap("choose-apps")): return [.ask(.chooseApps)]
    case (.ramadan, .tap("save")): return save(state, now)
    case (.ramadan, .tap(let id)):
      guard let field = Field(rawValue: id) else { return [] }
      state.editing = field
      return [.go(.ramadanTime)]
    case (.ramadanTime, .time("time", let time)):
      state.times[state.editing] = time
      return []
    case (.ramadanDay, .day("day", let date)):
      state.day = Night(containing: date, in: now.calendar)
      return []
    case (.ramadanTime, .tap("done")), (.ramadanDay, .tap("done")): return [.back]
    default: return []
    }
  }

  private static func save(_ state: State, _ now: Snapshot) -> [PageStep] {
    guard inOrder(state, now) else { return [] }
    let ramadan = Ramadan(
      first: firstDay(state, now), suhoor: time(.suhoor, state, now),
      backToSleep: time(.backToSleep, state, now), up: time(.up, state, now),
      lock: time(.lock, state, now),
      secondLockName: LifeChangeWords().name(of: .backToSleep).text)
    return [.send(.plan(.ramadan(ramadan))), .close]
  }
}

extension PageID {
  public static let ramadan = PageID("ramadan")
  static let ramadanTime = PageID("ramadan-time")
  static let ramadanDay = PageID("ramadan-day")
}
