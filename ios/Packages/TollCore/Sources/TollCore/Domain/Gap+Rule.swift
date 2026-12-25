import Foundation

extension Gap {
  public enum Verdict: Equatable, Sendable {
    case smooth, hard, screenTimeOff, hold
  }

  public static func verdict(_ tally: Tally, _ config: TollConfig) -> Verdict {
    if tally.screenTimeOff { return .screenTimeOff }
    if tally.pausesInGap >= config.gap.hardPauses { return .hard }
    if tally.nights.count >= config.gap.smoothMinNights,
      tally.pausesInGap <= config.gap.smoothMaxPauses
    {
      return .smooth
    }
    return .hold
  }

  /// Monday `week`'s judgement of the week before it (D76): smooth grows by a step, up to the
  /// buffer's target and never past `gap.cap` (D135), unless frozen or still owed smooth weeks after an ease; hard or Screen Time
  /// off eases by a step; Screen Time off also freezes growth for the next Mondays. Anything else
  /// holds. Returns the new number. Both sides use the same rule, each with its own step (#144).
  mutating func judge(
    _ tally: Tally, week: Date, calendar: Calendar, config: TollConfig, step: Int? = nil
  ) -> Int {
    guard mode == .grows else { return minutes }
    let step = step ?? config.gap.step
    let verdict = Self.verdict(tally, config)
    let ease = verdict == .hard || verdict == .screenTimeOff
    if verdict == .screenTimeOff {
      frozenThrough = calendar.date(
        byAdding: .day, value: 7 * config.gap.offFreezeWeeks, to: week)
    }
    streak = verdict == .smooth ? streak + 1 : 0
    let needed = eased ? config.gap.smoothAfterEase : 1
    let frozen = frozenThrough.map { week <= $0 } ?? false
    // A target from before D135 may be past the cap; growing stops at the cap all the same.
    let top = min(target, config.gap.cap)
    let grow = verdict == .smooth && streak >= needed && !frozen && minutes < top
    var next = minutes
    if grow { next = min(next + step, top) }
    if ease { next -= step }
    if grow { streak = 0 }
    eased = (eased && !grow) || ease
    return max(next, 0)
  }
}
