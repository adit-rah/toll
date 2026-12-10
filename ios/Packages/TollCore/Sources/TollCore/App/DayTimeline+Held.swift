import Foundation

extension DayTimeline {
  /// A block that's on until an end none of its hours here end at began in another time zone
  /// (D148). It's drawn as one occurrence, on now, from its longest hours before that end, joined
  /// with any of its hours here that overlap it, since those carry the lock on. Otherwise the
  /// occurrences are as worked out.
  static func joiningHeld(
    _ block: Block, _ occurrences: [TimeWindow.Night], state: DuskState, now: Date,
    calendar: Calendar
  ) -> [TimeWindow.Night] {
    guard let end = state.runtime.active[block.id], end > now,
      block.schedule.occurrence(containing: end.addingTimeInterval(-1), calendar: calendar)?.end
        != end
    else { return occurrences }
    let longest = TimeInterval((block.schedule.windows.map(\.minutes).max() ?? 0) * 60)
    var held = TimeWindow.Night(start: min(now, end.addingTimeInterval(-longest)), end: end)
    var rest: [TimeWindow.Night] = []
    for occurrence in occurrences {
      if occurrence.start < held.end, occurrence.end > held.start {
        held = .init(start: min(held.start, occurrence.start), end: max(held.end, occurrence.end))
      } else {
        rest.append(occurrence)
      }
    }
    return rest + [held]
  }
}
