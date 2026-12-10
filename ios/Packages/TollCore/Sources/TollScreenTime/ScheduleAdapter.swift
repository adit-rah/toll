#if os(iOS)
  @preconcurrency import DeviceActivity
  import Foundation
  import OSLog
  import TollCore

  /// SchedulePort on DeviceActivity: a repeating schedule per window with a sweep after it, the
  /// noon wake and the door's interval. They only wake the monitor; the engine decides
  /// (docs/architecture.md).
  public struct ScheduleAdapter: SchedulePort {
    private let config: TollConfig
    private let logger = Logger(subsystem: "com.advan.toll", category: "schedule")

    public init(config: TollConfig = .defaults) {
      self.config = config
    }

    /// Compares with what DeviceActivity has: starts a window or sweep it lacks or has with other
    /// times, and stops the stale. iOS can drop schedules (Screen Time access removed and given
    /// back, a restore), and the app's launch puts them back (D130). One already right is never
    /// started again: starting a schedule inside its interval wakes the monitor at once.
    public func monitor(windows: [TimeWindow]) throws {
      let center = DeviceActivityCenter()
      var wanted: [DeviceActivityName: DeviceActivitySchedule] = [:]
      for window in windows where window.isValid {
        wanted[Activity.window(window).name] = DeviceActivitySchedule(
          intervalStart: window.start.components, intervalEnd: window.end.components,
          repeats: true)
        let sweep = NightEnd.sweep(after: window, config: config)
        wanted[Activity.sweep(window).name] = DeviceActivitySchedule(
          intervalStart: sweep.start.components, intervalEnd: sweep.end.components, repeats: true,
          warningTime: DateComponents(minute: sweep.warningMinutes))
      }
      let stale = center.activities.filter { name in
        switch Activity(name) {
        case .window, .sweep: wanted[name] == nil
        case .turn, .door, .hold: false
        case .unknown: true
        }
      }
      if !stale.isEmpty { center.stopMonitoring(stale) }
      for (name, schedule) in wanted where !Self.same(center.schedule(for: name), schedule) {
        logger.info("starting \(name.rawValue, privacy: .public)")
        try center.startMonitoring(name, during: schedule)
      }
    }

    public func keep(hours: WeeklySchedule, hold: Date?) {
      WindowsFile().keep(hours, hold: hold) { message in
        logger.error("windows.json \(message, privacy: .public)")
      }
    }

    /// The window names and the file written beside the state together (D149). An empty list of
    /// activities is a read that failed, since Dusk's own activity woke the monitor: the file
    /// answers alone. Which answered is logged, to learn on a phone whether the file is ever
    /// needed (device rows 322, 323 and 486).
    public func registeredHours() -> WeeklySchedule? {
      let activities = DeviceActivityCenter().activities
      let file = WindowsFile().read()
      let names: [TimeWindow]? =
        activities.isEmpty
        ? nil
        : activities.compactMap { name -> TimeWindow? in
          guard case .window(let window) = Activity(name) else { return nil }
          return window
        }
      let named = names.map { "\($0.count) windows" } ?? "none listed"
      let kept = file.map { "\($0.rules.count) windows" } ?? "unreadable"
      logger.notice(
        "registered hours: activity names \(named, privacy: .public), windows.json \(kept, privacy: .public)"
      )
      return .registered(names: names, file: file)
    }

    /// By the minutes Dusk sets, whatever parts iOS hands them back in: a 105-minute warning may
    /// come back as 1 hour 45, and a false difference would start the schedule again every time.
    static func same(_ have: DeviceActivitySchedule?, _ want: DeviceActivitySchedule) -> Bool {
      guard let have else { return false }
      return NightEnd.minutes(have.intervalStart) == NightEnd.minutes(want.intervalStart)
        && NightEnd.minutes(have.intervalEnd) == NightEnd.minutes(want.intervalEnd)
        && have.repeats == want.repeats
        && NightEnd.minutes(have.warningTime) == NightEnd.minutes(want.warningTime)
    }

    /// From the end of the wait, at least the platform's minimum interval (15 minutes), warning at
    /// the pause's own minutes (D67, D136): the warning is the timer that runs with the app closed
    /// (D31). Its start lifts the block's shield; the warning puts it back. One pause at a time, so
    /// one activity, whichever block it's for.
    public func startDoor(_ door: Door, config: TollConfig) throws {
      let calendar = Calendar.current
      let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
      let interval = DoorRules.intervalMinutes(door, config: config)
      let end = door.waitEndsAt.addingTimeInterval(TimeInterval(interval * 60))
      let schedule = DeviceActivitySchedule(
        intervalStart: calendar.dateComponents(parts, from: door.waitEndsAt),
        intervalEnd: calendar.dateComponents(parts, from: end), repeats: false,
        warningTime: DateComponents(minute: interval - door.length(config)))
      do {
        try DeviceActivityCenter().startMonitoring(Activity.door.name, during: schedule)
      } catch {
        logger.error("door schedule failed: \(error.localizedDescription, privacy: .public)")
        throw error
      }
    }

    public func stopDoor() {
      DeviceActivityCenter().stopMonitoring([Activity.door.name])
    }

    /// Asked on every saved reconcile, so it starts the wake only when DeviceActivity doesn't have
    /// it, and stops any other turn. A failure is tried again at the next reconcile.
    public func monitor(turn: TimeWindow?) {
      let center = DeviceActivityCenter()
      let wanted = turn.map { Activity.turn($0).name }
      let turns = center.activities.filter {
        if case .turn = Activity($0) { true } else { false }
      }
      let stale = turns.filter { $0 != wanted }
      if !stale.isEmpty { center.stopMonitoring(stale) }
      guard let turn, let wanted, !turns.contains(wanted) else { return }
      do {
        try center.startMonitoring(
          wanted,
          during: DeviceActivitySchedule(
            intervalStart: turn.start.components, intervalEnd: turn.end.components, repeats: true))
      } catch {
        logger.error("turn schedule failed: \(error.localizedDescription, privacy: .public)")
      }
    }
  }

  extension ScheduleAdapter {
    /// From the lock's end as the wall clock reads it, the sweep's length (two hours) with its
    /// warning 15 minutes in: three wakes, as a window's end has its sweep's (D130, D148). Asked on
    /// every saved reconcile with the end in the clock's time, so it's dated again after a clock or
    /// zone change, and started only when it differs and is still to come: starting it inside its
    /// interval would wake the monitor at once, and DeviceActivity may forget one that's passed.
    public func monitor(hold: Date?) {
      let center = DeviceActivityCenter()
      let name = Activity.hold.name
      guard let hold else {
        if center.activities.contains(name) { center.stopMonitoring([name]) }
        return
      }
      guard scheduledHold() != hold, hold > Date() else { return }
      let calendar = Calendar.current
      let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
      let end = hold.addingTimeInterval(TimeInterval(config.sweep.minutes * 60))
      do {
        try center.startMonitoring(
          name,
          during: DeviceActivitySchedule(
            intervalStart: calendar.dateComponents(parts, from: hold),
            intervalEnd: calendar.dateComponents(parts, from: end), repeats: false,
            warningTime: DateComponents(
              minute: config.sweep.minutes - config.sweep.warningMinutes)))
      } catch {
        logger.error("hold schedule failed: \(error.localizedDescription, privacy: .public)")
      }
    }

    /// The wake at a lock's end as kept beside the hours (D148, D149): an instant, so neither
    /// DeviceActivity nor the zone the phone is in now decides it for a wake that can't read.
    public func registeredHold() -> Date? {
      WindowsFile().readHold()
    }

    /// When DeviceActivity has the wake, read in the zone the phone is in now: after another
    /// change of zone it differs, and is dated again. Nil with none, or when it can't say.
    private func scheduledHold() -> Date? {
      guard let schedule = DeviceActivityCenter().schedule(for: Activity.hold.name) else {
        return nil
      }
      return Calendar.current.date(from: schedule.intervalStart)
    }
  }

  extension Coordinator {
    /// The coordinator every host uses: the App Group file, the shield, DeviceActivity and the log.
    public static func live(config: TollConfig = .defaults) -> Coordinator {
      Coordinator(
        store: DuskStore(), shield: ShieldAdapter(), schedule: ScheduleAdapter(config: config),
        log: TransitionLog(), config: config)
    }

    /// Reconcile now, with the system clock: what a host does when it wakes (B-5).
    @discardableResult
    public func wake(_ cause: ReconcileCause, _ commands: [Command] = []) -> Outcome {
      run(cause, commands, clock: SystemClock())
    }

    /// The monitor's wake at the week's turn (#127): on Monday it judges the buffers, and when one
    /// changed, that night's heads-up moves to the new lock though Dusk stays closed.
    public func turn() {
      let outcome = wake(.weekTurn)
      guard outcome.access == .saved,
        let plan = WeekTurn.headsUps(
          outcome.state, now: Date(), calendar: .current, config: config)
      else { return }
      HeadsUpNotifications.replaceIfAllowed(
        plan,
        dawn: WeekTurn.dawnReminders(
          outcome.state, now: Date(), calendar: .current, config: config),
        notices: WeekTurn.notices(outcome.state, now: Date(), calendar: .current, config: config))
    }
  }

  extension Coordinator.Outcome {
    /// The monitor's sweep: a night that just ended goes into the night log now, not when Dusk is
    /// next opened (#140). Never from a state it couldn't read; stamped with the artifact this
    /// build carries.
    public func recordNight() {
      guard access != nil else { return }
      NightKeeper().keepRecent(
        state, model: .fixed(BundledModel.version), now: Date(), calendar: .current)
    }
  }
#endif
