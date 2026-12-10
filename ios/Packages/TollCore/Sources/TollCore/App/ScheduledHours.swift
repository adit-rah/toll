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

  /// What may be on, for a wake that can't read the state: every window DeviceActivity names and
  /// every window `windows.json` holds. A window takes the file's days; one only DeviceActivity
  /// names holds every day, since its name has none. `names` is nil when DeviceActivity listed no
  /// activity at all: Dusk's own woke the monitor, so that's a read that failed, and the file
  /// answers alone. Nil when neither can be read: uncertain is held (D130).
  public static func registered(names: [TimeWindow]?, file: WeeklySchedule?) -> WeeklySchedule? {
    guard let names else { return file }
    let known = Set(file?.windows ?? [])
    let named = names.filter { !known.contains($0) }.map { Rule(days: Weekday.all, window: $0) }
    return merged((file?.rules ?? []) + named)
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
  /// What reconcile registers, with the days: nothing after the free nights unbought, unless a
  /// block begun in them is still on (D130, D141). Its windows are `Effects.windows`'.
  public static func scheduledHours(_ state: DuskState) -> WeeklySchedule {
    let entitled = state.trial.entitled || !state.runtime.active.isEmpty
    return entitled ? .scheduled(state.lockBlocks) : WeeklySchedule(rules: [])
  }
}
