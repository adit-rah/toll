import Foundation

/// The one path every change takes, in the app and in every extension (B-5): commands and reconcile
/// in a single write of the state, then each effect handed to its port.
public struct Coordinator<State: LockHost>: Sendable {
  public struct Outcome: Sendable {
    public var state: State
    public var effects: Effects
    /// The first command that was refused, if any; the others still applied and reconcile still ran.
    public var error: CommandError?
    /// Nil when the state couldn't be read: nothing ran, and no effect was performed but lifting
    /// the shield after a window's end (`NightEnd.liftsUnread`).
    public var access: StateAccess?
  }

  let store: any StatePort<State>
  let shield: any ShieldPort
  let schedule: any SchedulePort
  let log: any LogPort
  public let config: State.Config

  public init(
    store: any StatePort<State>, shield: any ShieldPort, schedule: any SchedulePort,
    log: any LogPort,
    config: State.Config = .defaults
  ) {
    self.store = store
    self.shield = shield
    self.schedule = schedule
    self.log = log
    self.config = config
  }

  @discardableResult
  public func run(_ cause: ReconcileCause, _ commands: [State.Command] = [], clock: any TollClock)
    -> Outcome
  {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = clock.timeZone
    let now = clock.now
    let monotonic = clock.monotonic
    let config = config
    let stored = store.update(
      { state, access -> Outcome in
        var error: CommandError?
        // Nothing it changes would be saved: reconcile what's there, and say so.
        if access == .readOnly, !commands.isEmpty { error = .readOnly }
        for command in commands where access == .saved {
          if let refused = state.apply(
            command, now: now, calendar: calendar, config: config), error == nil
          {
            error = refused
          }
        }
        let effects = Engine.reconcile(
          &state, wall: now, monotonic: monotonic, calendar: calendar, cause: cause, config: config)
        return Outcome(state: state, effects: effects, error: error)
      },
      written: { outcome, access in
        // After the write, before the file's lock goes (#244, D142): stores go by a block's place in
        // `blocks`, so a plan from a state another process has since changed, applied after that
        // process's own, could leave a block's apps in no store. A block screen reading the file
        // as it lies already sees the new state. Read only, it follows the state as read.
        shield.apply(outcome.effects.shield)
        // The hours for a wake that can't read, from the state just saved, under its lock (D149):
        // before any schedule starts or stops, so a start that fails can't leave them short, and
        // no other process can write older ones after. With them, the wake at the end of a lock
        // from another time zone, as the instant it is (D148).
        if access == .saved {
          schedule.keep(hours: Engine.scheduledHours(outcome.state), hold: outcome.effects.hold)
        }
      })
    // An empty state reconciled would lift the shield and stop every schedule: do nothing instead,
    // and let the next wake that can read the file decide. Except after a window's end, when
    // nothing Dusk registered holds now: then the shield comes down (B-4, D130).
    guard let stored else {
      if NightEnd.liftsUnread(
        cause, now: now, hours: schedule.registeredHours(), hold: schedule.registeredHold(),
        calendar: calendar)
      {
        shield.apply(.off)
      }
      return Outcome(state: State(), effects: Effects(shield: .off), error: nil, access: nil)
    }
    var outcome = stored.value
    outcome.access = stored.access
    perform(outcome.effects, saved: stored.access == .saved)
    return outcome
  }

  /// The shield is already set, inside the update. Read only, nothing is logged and schedules
  /// aren't touched: what they were set to couldn't be saved, so every wake would set them again,
  /// and a line for a change that wasn't kept would be read as a fact of the night.
  private func perform(_ effects: Effects, saved: Bool) {
    guard saved else { return }
    if let line = effects.log { log.append(line) }
    if let windows = effects.windows {
      do {
        try schedule.monitor(windows: windows)
      } catch {
        // Forgotten, so the next wake tries again.
        _ = store.update { $0.runtime.scheduledWindows = nil }
      }
    }
    switch effects.door {
    case .start(let door):
      // The app's own timer and the next reconcile still open and close it by the stored times.
      try? schedule.startDoor(door, config: config.lock)
    case .stop:
      schedule.stopDoor()
    case nil:
      break
    }
    schedule.monitor(turn: effects.turn)
    schedule.monitor(hold: effects.hold)
  }
}
