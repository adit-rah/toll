import Foundation

/// The night Dawn belongs to: the night's lock hours, and its end at wake.
public struct DawnNight: Hashable, Sendable, Identifiable {
  public var id: Date { lock }
  /// The night's key, noon to noon.
  public var night: Date
  /// When the lock started: bed minus the gap (D76).
  public var lock: Date
  /// When the rise starts: `dawn.minutes` before the night ends.
  public var dawn: Date
  /// The night's end, at wake: full light by then. The buffer after waking (#144) doesn't move it.
  public var end: Date
  /// The lock's end, after the buffer after waking.
  public var lockEnd: Date
}

/// Dawn's rules (D123): when Start dawn shows, when Start is allowed, what stops a running Dawn,
/// and the night's record. The light itself is `DawnLight`.
public enum DawnRules {
  /// The night whose lock hours hold `now`, the night's block on, whether or not the person is home.
  public static func night(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) -> DawnNight? {
    guard let sleep = state.lockSleep, sleep.isOn,
      let hours = sleep.schedule.occurrence(containing: now, calendar: calendar)
    else { return nil }
    let end = hours.end.addingTimeInterval(-TimeInterval(state.after.minutes * 60))
    return DawnNight(
      night: nightKey(hours.start, calendar), lock: hours.start,
      dawn: DawnLight.start(end: end, config: config.dawn), end: end, lockEnd: hours.end)
  }

  /// Start dawn under Tonight's state: Dawn on, free nights left or bought, Dusk not turned off
  /// (D141), a phone whose black is dark, inside the night's lock hours before it ends, and Dawn
  /// not already on screen. The gap before bed counts: it's inside the lock.
  public static func offer(
    _ state: DuskState, now: Date, calendar: Calendar, oled: Bool, running: Bool,
    config: TollConfig = .defaults
  ) -> DawnNight? {
    guard state.dawn.on, state.trial.entitled, state.off(at: now) == nil, oled, !running,
      let night = night(state, now: now, calendar: calendar, config: config), now < night.end
    else { return nil }
    return night
  }

  /// Start is allowed on a charger, or unplugged with `startBattery` or more. A level iOS can't
  /// report (the simulator) doesn't stop it.
  public static func canStart(_ power: DawnPower, config: TollConfig = .defaults) -> Bool {
    power.charging || (power.level ?? 1) >= config.dawn.startBattery
  }

  /// What a running Dawn does about the battery and the heat.
  public enum Verdict: Equatable, Sendable {
    case go
    /// Seriously hot: the brightness holds where it is.
    case hold
    case stop(DawnRun.Stop)
  }

  /// Critically hot stops it; unplugged at `stopBattery` or under stops it; seriously hot holds
  /// the brightness. Charging is left to iOS.
  public static func check(_ power: DawnPower, heat: DawnHeat, config: TollConfig = .defaults)
    -> Verdict
  {
    if heat >= .critical { return .stop(.heat) }
    if !power.charging, let level = power.level, level <= config.dawn.stopBattery {
      return .stop(.battery)
    }
    return heat >= .serious ? .hold : .go
  }

  static func apply(
    _ change: DawnChange, to state: inout DuskState, now: Date, calendar: Calendar,
    config: TollConfig
  ) {
    switch change {
    case .on(let on):
      state.dawn.on = on
      if !on { state.dawn.reminder = false }
    case .reminder(let on):
      state.dawn.reminder = on && state.dawn.on
    case .start:
      guard let night = night(state, now: now, calendar: calendar, config: config) else { return }
      state.dawn.run = DawnRun(night: night.night, started: now)
    case .stop(let stop):
      guard var run = state.dawn.run, run.isOpen else { return }
      run.stop = stop
      run.stoppedAt = now
      state.dawn.run = run
    }
  }

  /// Last night's card's line (D123): why there was no dawn, when something other than the person
  /// or the morning stopped it.
  public static func stoppedLine(_ run: DawnRun?, night: Date, calendar: Calendar) -> String? {
    guard let run, run.night == night, let stop = run.stop, stop.tellsMorning,
      let at = run.stoppedAt
    else { return nil }
    return Copy.Dawn.stopped(at: Copy.time(at, in: calendar), stop)
  }
}
