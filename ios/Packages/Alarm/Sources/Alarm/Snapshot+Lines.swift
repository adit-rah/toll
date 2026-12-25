import Foundation
import Promises

extension Snapshot {
  /// The plan's times read from its lines, for a plan that doesn't give `plannedWakes`. Nil with no plan
  /// to read, or one that hides its alarm for a reason of its own.
  var fromLines: [PlannedWake]? {
    guard let plan else { return nil }
    let hidden = plan.leftOut.first { $0.kind == .alarm }?.why
    guard [nil, .theyRemovedIt, .notAsked].contains(hidden) else { return nil }
    return (-1...Numbers.mornings).map { offset in
      let night = night.adding(offset, in: calendar)
      let lines = night.isWeekend(in: calendar) ? plan.weekend ?? plan.lines : plan.lines
      let line = lines.first { $0.kind == .alarm }
      let usual = line.flatMap { ownUnlock(night, $0) ?? $0.time }
      return PlannedWake(night, usual: usual, early: early(night, besides: [line?.time, usual]))
    }
  }

  /// An alarm that goes with the unlock, on a weekday that unlocks at another time than the rest.
  private func ownUnlock(_ night: Night, _ line: PlanLine) -> TimeOfDay? {
    guard !line.byHand, let hours = usual?.byWeekday,
      let own = hours[night.weekday(in: calendar)]?.unlock
    else { return nil }
    let weekend = [6, 7]
    let isWeekend = night.isWeekend(in: calendar)
    let same = hours.filter { weekend.contains($0.key) == isWeekend }.map(\.value.unlock)
    let count = { (time: TimeOfDay) in same.count { $0 == time } }
    return same.contains { count($0) > count(own) } ? own : nil
  }

  private func early(_ night: Night, besides known: [TimeOfDay?]) -> PlannedWake.Early? {
    guard let tonight, tonight.night == night,
      let time = tonight.lines.first(where: { $0.line.kind == .alarm })?.line.time,
      !known.contains(time)
    else { return nil }
    return PlannedWake.Early(time, agreed: .distantPast)
  }
}
