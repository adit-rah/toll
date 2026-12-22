/// How a night counts for Dusk (#313): whether the lock came when it was due. A night the person
/// chose not to have isn't one Dusk missed, and one the log can't explain says so.
public enum LockOutcome: String, Codable, Sendable, CaseIterable {
  case onTime = "on_time"
  case late
  case missed
  /// Away, Screen Time access off, or Dusk off: not a night Dusk should have locked.
  case notDue = "not_due"
  case unknown

  /// A night apps were due to lock.
  public var due: Bool { [.onTime, .late, .missed].contains(self) }
}
