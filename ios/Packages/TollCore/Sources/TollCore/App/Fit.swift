import Foundation

/// Dusk fitted to the person's sleep (#144): their sleep, bed to wake, and a buffer each side that
/// starts gently and grows toward its target. Onboarding sends it with setup; the one-time flow and
/// Settings send it alone.
public struct Fit: Equatable, Sendable {
  public struct Buffer: Equatable, Sendable {
    /// Tonight's minutes.
    public var start: Int
    /// What the weekly rule grows it toward.
    public var target: Int

    public init(start: Int, target: Int) {
      self.start = start
      self.target = target
    }

    /// Off: a start of 0 keeps that side fixed at none rather than growing from nothing.
    public var off: Bool { start == 0 }

    /// What it becomes in the state: growing from its start, or none.
    var setting: Gap.Setting { off ? .fixed(0) : .grows(start) }
  }

  /// Bed to wake, weekends apart when they differ; nil keeps the night's hours.
  public var sleep: WeeklySchedule?
  public var before: Buffer
  public var after: Buffer
  /// Read from Apple Health: the night log is corrected with its sleep.
  public var health: Bool

  public init(sleep: WeeklySchedule?, before: Buffer, after: Buffer, health: Bool) {
    self.sleep = sleep
    self.before = before
    self.after = after
    self.health = health
  }

  public subscript(side: Gap.Side) -> Buffer {
    get { side == .before ? before : after }
    set {
      switch side {
      case .before: before = newValue
      case .after: after = newValue
      }
    }
  }
}

extension Fit {
  /// What a new person is offered: the recommended baseline (`TollConfig.suggestion`), each side
  /// growing from its start. Health fits the hours, not these. Someone with weeks of their own
  /// nights gets their fitted targets instead (#145).
  public static func suggested(
    sleep: WeeklySchedule?, health: Bool, suggestion: BufferSuggestion? = nil,
    config: TollConfig = .defaults
  ) -> Fit {
    let targets = suggestion ?? BufferSuggestion(config: config)
    // Growing stops at the cap (D135), so a fitted target past it is offered at the cap.
    let before = Gap.clamped(target: targets.before, limits: config.limits(.before))
    let after = Gap.clamped(target: targets.after, limits: config.limits(.after))
    return Fit(
      sleep: sleep,
      before: Buffer(start: min(config.gap.start, before), target: before),
      after: Buffer(start: min(config.after.start, after), target: after),
      health: health)
  }

  /// Someone already using Dusk (the one-time flow): their night as it is and the same baseline
  /// as a new person, keeping their gap where it already starts at the baseline's start or more.
  /// A target fitted from their weeks (#145) holds even over their gap: it's the level below the
  /// one they kept finding hard.
  public static func existing(
    _ state: DuskState, suggestion: BufferSuggestion? = nil, config: TollConfig = .defaults
  ) -> Fit {
    var fit = suggested(
      sleep: state.sleepBlock?.schedule, health: state.health, suggestion: suggestion,
      config: config)
    let gap = state.gap.upcoming
    if gap >= fit.before.start {
      fit.before =
        suggestion?.fitted.contains(.before) == true
        ? Buffer(start: min(gap, fit.before.target), target: fit.before.target)
        : Buffer(start: gap, target: max(fit.before.target, gap))
    }
    return fit
  }

  /// Fitted: the night's hours as chosen, and both buffers growing from their starts.
  static func apply(
    _ fit: Fit, to state: inout DuskState, now: Date, calendar: Calendar, config: TollConfig
  ) -> CommandError? {
    if let schedule = fit.sleep, var sleep = state.sleepBlock {
      if case .save(let held) = state.pending[sleep.id] { sleep = held }
      sleep.schedule = schedule
      if let error = Engine.apply(
        .saveBlock(sleep), to: &state, now: now, calendar: calendar, config: config)
      {
        return error
      }
    }
    for side in Gap.Side.allCases {
      // A buffer already past what growing reaches, chosen by hand, stays as it is, fixed (D135).
      let buffer = fit[side]
      let setting =
        buffer.start > config.limits(side).growsUpTo ? .fixed(buffer.start) : buffer.setting
      GapRules.set(
        side, setting, target: buffer.target, &state, now: now, calendar: calendar,
        config: config)
    }
    state.health = fit.health
    return nil
  }

  /// A new install's buffers, before the first night: in force at once, growing from the start,
  /// or none where the start is 0.
  static func install(_ fit: Fit, config: TollConfig) -> (before: Gap, after: Gap) {
    func gap(_ side: Gap.Side) -> Gap {
      let target = Gap.clamped(target: fit[side].target, limits: config.limits(side))
      return fit[side].off ? .none(target: target) : .growing(from: fit[side].start, to: target)
    }
    return (gap(.before), gap(.after))
  }
}
