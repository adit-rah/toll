#if os(iOS)
  import Foundation
  import Lock
  import LockOnPhone
  import TollCore

  extension Coordinator where State == DuskState {
    /// The coordinator every host uses: the App Group file, the shield, DeviceActivity and the log.
    public static func live(config: TollConfig = .defaults) -> Coordinator<DuskState> {
      Coordinator(
        store: DuskStore(), shield: ShieldAdapter(), schedule: ScheduleAdapter(config: config.lock),
        log: TransitionLog(), config: config)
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

  extension Coordinator.Outcome where State == DuskState {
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
