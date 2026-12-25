import Foundation
import Promises

/// Being woken, for one night or the next several.
extension Moment {
  /// The alarm's time after this night, as every week has it. A night with no lock, or a skipped one,
  /// is woken like the others of its kind. Nil with no alarm in the plan.
  func alarm(on night: Night) -> TimeOfDay? {
    guard let all = shownHours else { return nil }
    let weekend = night.isWeekend(in: calendar)
    let usual =
      all.byWeekday[night.weekday(in: calendar)]
      ?? (weekend ? all.byWeekday[6] ?? all.byWeekday[7] : nil) ?? weeknight
      ?? all.byWeekday.min { $0.key < $1.key }?.value
    return usual.flatMap { hours in
      Lines.day(lineInput(hours, weekend: weekend)).lines.first { $0.kind == .alarm }?.time
    }
  }

  /// Last night's, tonight's and the next seven. Nil when the file can't be read.
  func plannedWakes() -> Fact<[PlannedWake]>? {
    guard !careful else { return nil }
    let wakes = (-1...Numbers.morningsAhead).map { days in
      let after = night.adding(days, in: calendar)
      let usual = alarm(on: after)
      let early = state.earlyWake.flatMap { agreed in
        agreed.night == after && usual != nil
          ? PlannedWake.Early(agreed.time, agreed: agreed.agreed) : nil
      }
      return PlannedWake(after, usual: usual, early: early)
    }
    return Fact(wakes, source: .told, asOf: now)
  }
}
