import Foundation

/// The hours DeviceActivity is asked to monitor, with the days each starts on (D130, D149). Its
/// schedules repeat every day, so the days live only in `windows.json`, for a wake that can't read
/// the state: a weekend-only window doesn't hold on a weekday morning.
extension WeeklySchedule {
  /// One rule per distinct window across the blocks that are on, its days every day any of them
  /// starts it, by start and then end.
  public static func scheduled(_ blocks: [Block]) -> WeeklySchedule {
    merged(blocks.filter(\.isOn).flatMap(\.schedule.rules))
  }

  /// Both at once: every window either has, on every day either starts it. What `windows.json`
  /// holds while the schedules change, so a change that fails part way never leaves it short of a
  /// window or a day that may be on.
  public static func union(_ a: WeeklySchedule, _ b: WeeklySchedule) -> WeeklySchedule {
    merged(a.rules + b.rules)
  }

  /// DeviceActivity's windows, with the days `windows.json` gives each. A window the file doesn't
  /// have, or a file that can't be read, holds every day: uncertain is held (D130).
  public static func registered(windows: [TimeWindow], days file: WeeklySchedule?)
    -> WeeklySchedule
  {
    merged(
      windows.map { window in
        let days = file?.rules.filter { $0.window == window }.map(\.days)
        guard let days, !days.isEmpty else { return Rule(days: Weekday.all, window: window) }
        return Rule(days: days.reduce(into: []) { $0.formUnion($1) }, window: window)
      })
  }

  static func merged(_ rules: [Rule]) -> WeeklySchedule {
    var days: [TimeWindow: Set<Weekday>] = [:]
    for rule in rules { days[rule.window, default: []].formUnion(rule.days) }
    return WeeklySchedule(
      rules: days.map { Rule(days: $0.value, window: $0.key) }
        .sorted {
          ($0.window.start.minuteOfDay, $0.window.end.minuteOfDay)
            < ($1.window.start.minuteOfDay, $1.window.end.minuteOfDay)
        })
  }
}

extension Engine {
  /// DeviceActivity's schedules repeat every day, so days that change on hours that don't change no
  /// schedule, and reconcile, which compares windows, hands nothing over. `windows.json` still has
  /// to follow, or a day added to a block would read as off to a wake that can't read the state.
  /// `before` is the state before this run's commands; the hours go over when they differ.
  public static func handOverDays(_ effects: inout Effects, before: DuskState, after: DuskState) {
    guard effects.hours == nil else { return }
    let hours = scheduledHours(after)
    if hours != scheduledHours(before) { effects.hours = hours }
  }

  /// What reconcile registers: nothing after the free nights unbought, unless a block begun in them
  /// is still on (D130, D141).
  static func scheduledHours(_ state: DuskState) -> WeeklySchedule {
    let entitled = state.trial.entitled || !state.runtime.active.isEmpty
    return entitled ? .scheduled(state.lockBlocks) : WeeklySchedule(rules: [])
  }
}
