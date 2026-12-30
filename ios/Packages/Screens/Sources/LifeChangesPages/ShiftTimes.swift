import Foundation
import Pages
import Promises
import Words

/// Which days someone works, and when they sleep around each kind. The plan works out the lock.
public enum ShiftTimes: Feature {
  public static let pages: [PageID] = [.shifts, .shiftDay, .shiftTimes]

  public enum End: String, CaseIterable, Sendable {
    case asleep, awake
  }

  public struct State: Equatable, Sendable {
    var kinds: [Int: Shifts.Kind] = [:]
    var times: [Shifts.Kind: [End: TimeOfDay]] = [:]
    var editing = 2
  }

  /// Monday first, as drawn.
  private static let week = [2, 3, 4, 5, 6, 7, 1]

  /// What the wheels start at before anything is saved.
  private static func start(of kind: Shifts.Kind) -> [End: TimeOfDay] {
    switch kind {
    case .day: [.asleep: TimeOfDay(22, 0), .awake: TimeOfDay(6, 0)]
    case .night: [.asleep: TimeOfDay(8, 30), .awake: TimeOfDay(16, 0)]
    case .off: [.asleep: TimeOfDay(23, 30), .awake: TimeOfDay(8, 0)]
    }
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  static func kind(_ weekday: Int, _ state: State, _ now: Snapshot) -> Shifts.Kind {
    state.kinds[weekday] ?? now.facts.value(.shifts, at: now.now)?.byWeekday[weekday] ?? .off
  }

  static func time(_ end: End, of kind: Shifts.Kind, _ state: State, _ now: Snapshot) -> TimeOfDay {
    if let chosen = state.times[kind]?[end] { return chosen }
    if let saved = now.facts.value(.shifts, at: now.now)?.times[kind] {
      return end == .asleep ? saved.asleep : saved.awake
    }
    return start(of: kind)[end] ?? TimeOfDay(0)
  }

  private static func used(_ state: State, _ now: Snapshot) -> [Shifts.Kind] {
    Shifts.Kind.allCases.filter { kind in week.contains { self.kind($0, state, now) == kind } }
  }

  private static func worksAtAll(_ state: State, _ now: Snapshot) -> Bool {
    used(state, now) != [.off]
  }

  private static func dayName(_ weekday: Int, _ now: Snapshot) -> Phrase {
    var night = now.night
    for _ in 0..<6 where night.weekday(in: now.calendar) != weekday {
      night = night.adding(1, in: now.calendar)
    }
    let noon = night.date(at: TimeOfDay(12), in: now.calendar) ?? now.now
    return Phrase(Format.weekday(noon, in: now.calendar))
  }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let words = LifeChangeWords()
    guard !now.lock.isNight else {
      return Page(id, .list, wayOut: .close, title: words.shiftsTitle)
    }
    switch id {
    case .shiftDay:
      return Page(
        id, .list, wayOut: .back, title: dayName(state.editing, now),
        parts: [
          .choices(
            id: "kind",
            Shifts.Kind.allCases.map { Choice($0.rawValue, words.name(of: $0)) },
            chosen: [kind(state.editing, state, now).rawValue], many: false)
        ])
    case .shiftTimes:
      var parts: [Part] = []
      let kinds = used(state, now)
      for kind in kinds {
        // One kind of day needs no telling apart, and the two wheels then fit without scrolling.
        if kinds.count > 1 { parts.append(.heading(words.name(of: kind))) }
        for end in End.allCases {
          parts.append(.heading(words.name(of: end)))
          parts.append(
            .timePicker(
              id: "\(kind.rawValue).\(end.rawValue)", name: words.name(of: end),
              value: time(end, of: kind, state, now)))
        }
      }
      return Page(
        id, .list, wayOut: .back, title: words.sleepTitle, parts: parts,
        main: PageButton("save", words.saveShifts, .main))
    default:
      let rows = week.map { day in
        Row(
          "\(day)", dayName(day, now), end: .opens(words.name(of: kind(day, state, now))))
      }
      return Page(
        .shifts, .list, wayOut: .back, title: words.shiftsTitle, lead: words.shiftsLead,
        parts: [.words(words.tapDays), .rows(rows)],
        main: worksAtAll(state, now) ? PageButton("next", words.shared.next, .main) : nil,
        others: [PageButton("ask", words.askEachDay, .outline)])
    }
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    guard !now.lock.isNight else { return [] }
    switch (page, input) {
    case (.shifts, .tap("next")) where worksAtAll(state, now): return [.go(.shiftTimes)]
    case (.shifts, .tap("ask")):
      return [.send(.plan(.shifts(Shifts(byWeekday: [:], times: [:], askEachDay: true)))), .close]
    case (.shifts, .tap(let id)):
      guard let day = Int(id), week.contains(day) else { return [] }
      state.editing = day
      return [.go(.shiftDay)]
    case (.shiftDay, .choose("kind", let id)):
      guard let kind = Shifts.Kind(rawValue: id) else { return [] }
      state.kinds[state.editing] = kind
      return [.back]
    case (.shiftTimes, .time(let id, let time)):
      let names = id.split(separator: ".").map(String.init)
      guard names.count == 2, let kind = Shifts.Kind(rawValue: names[0]),
        let end = End(rawValue: names[1])
      else { return [] }
      state.times[kind, default: [:]][end] = time
      return []
    case (.shiftTimes, .tap("save")): return save(state, now)
    default: return []
    }
  }

  private static func save(_ state: State, _ now: Snapshot) -> [PageStep] {
    var byWeekday: [Int: Shifts.Kind] = [:]
    for day in week { byWeekday[day] = kind(day, state, now) }
    var times: [Shifts.Kind: Shifts.Sleep] = [:]
    for kind in used(state, now) {
      let asleep = time(.asleep, of: kind, state, now)
      let awake = time(.awake, of: kind, state, now)
      guard asleep != awake else { return [] }
      times[kind] = Shifts.Sleep(asleep: asleep, awake: awake)
    }
    return [.send(.plan(.shifts(Shifts(byWeekday: byWeekday, times: times)))), .close]
  }
}

extension PageID {
  public static let shifts = PageID("shifts")
  static let shiftDay = PageID("shift-day")
  static let shiftTimes = PageID("shift-times")
}
