import Foundation

/// Setup's choices so far (D133), so a force-quit, a crash or iOS closing Dusk while the person is
/// in iOS Settings doesn't send them back to Welcome. It lives in the app's own container, never
/// the App Group: no extension reads it, and nothing arms until Ready's Done, which removes it.
/// It's a convenience, not a record: one that can't be read is dropped and setup starts at
/// Welcome, as it did before it was kept.
public struct SetupDraft: Equatable, Sendable {
  /// Setup's screens after Welcome, in order.
  public enum Step: String, CaseIterable, Comparable, Sendable {
    case fit, sleep, around, screenTime, blocklist, home, ready

    public static func < (lhs: Step, rhs: Step) -> Bool {
      allCases.firstIndex(of: lhs) ?? 0 < allCases.firstIndex(of: rhs) ?? 0
    }
  }

  /// The screen the person was on.
  public var step: Step
  public var asleep: ClockTime
  public var wake: ClockTime
  public var weekendsDiffer: Bool
  public var weekendAsleep: ClockTime
  public var weekendWake: ClockTime
  public var before: Fit.Buffer
  public var after: Fit.Buffer
  /// "Use Apple Health" was chosen.
  public var health: Bool
  /// What Health said, so the sleep step says it again.
  public var estimate: SleepEstimate?
  /// The picker's own encoding of the apps chosen; only the Screen Time glue reads it.
  public var apps: Data?

  public init(
    step: Step, asleep: ClockTime, wake: ClockTime, weekendsDiffer: Bool,
    weekendAsleep: ClockTime, weekendWake: ClockTime, before: Fit.Buffer, after: Fit.Buffer,
    health: Bool, estimate: SleepEstimate?, apps: Data?
  ) {
    self.step = step
    self.asleep = asleep
    self.wake = wake
    self.weekendsDiffer = weekendsDiffer
    self.weekendAsleep = weekendAsleep
    self.weekendWake = weekendWake
    self.before = before
    self.after = after
    self.health = health
    self.estimate = estimate
    self.apps = apps
  }

  /// The screens to open again, Welcome's first step to the one left on, so Back works as it did.
  /// It stops short of a screen whose way in no longer holds: hours that can't be locked go back
  /// to the sleep step, Screen Time not allowed (changed in iOS Settings meanwhile) to its step,
  /// and apps that can't be read back, or are over the limit, to the apps. Home's answer is never
  /// kept, so no coordinate is written before Done (spec §9, D153): past it, the draft reopens on
  /// the home step, which finds where the phone is again.
  public func path(hoursValid: Bool, screenTime: Bool, appsChosen: Bool) -> [Step] {
    var last = min(step, .home)
    if !appsChosen { last = min(last, .blocklist) }
    if !screenTime { last = min(last, .screenTime) }
    if !hoursValid { last = min(last, .sleep) }
    return Step.allCases.filter { $0 <= last }
  }
}
