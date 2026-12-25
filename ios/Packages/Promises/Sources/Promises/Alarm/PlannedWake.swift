import Foundation

/// What the plan says about being woken after one night. The plan gives these and decides nothing more:
/// `Alarm` joins them with what someone chose for one morning and what iPhone holds, and every page,
/// message and widget reads its answer.
public struct PlannedWake: Codable, Sendable, Equatable {
  /// The night before that morning.
  public let night: Night
  /// The alarm's time on this day of the week, every week. Nil with no alarm in the plan.
  public let usual: TimeOfDay?
  /// "Wake at 6:30 am?", when they said yes to it for this morning.
  public let early: Early?

  public init(_ night: Night, usual: TimeOfDay?, early: Early? = nil) {
    self.night = night
    self.usual = usual
    self.early = early
  }

  public struct Early: Codable, Sendable, Equatable {
    public let time: TimeOfDay
    /// When they said yes, so the newer of two choices about one morning can win.
    public let agreed: Date

    public init(_ time: TimeOfDay, agreed: Date) {
      self.time = time
      self.agreed = agreed
    }
  }
}

extension FactKey where Value == [PlannedWake] {
  /// Nine, in order: last night's, tonight's and the next seven. Nil when the plan can't be read. No
  /// alarm in the plan is nine with no time, and the plan's own `leftOut` says why.
  public static var plannedWakes: Self { .init("alarm.planned") }
}

public func paceProbe() -> Int { 1 }
