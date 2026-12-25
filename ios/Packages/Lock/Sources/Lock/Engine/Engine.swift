import Foundation

/// The lock's core (docs/architecture.md). `act` turns an action into state;
/// `reconcile` decides what must be true now and returns the effects. Pure: the clock, the calendar
/// and the state come in, the state and the effects go out. Every process that wakes runs reconcile,
/// so whichever runs next corrects a callback that was missed (B-5).
public enum Engine {
  /// Launch and foreground run often and change nothing most times; only a change is worth a line.
  /// Every other cause is a wake the device protocol needs to see, changed or not.
  static let quietCauses: Set<ReconcileCause> = [.launch, .foreground]
  /// The app's own wakes check DeviceActivity's schedules; a monitor wake never does, since
  /// starting a schedule inside its interval wakes the monitor again.
  static let checkCauses: Set<ReconcileCause> = [.launch, .foreground]
  /// CLMonitor watches at most 20 conditions.
  static let maxPlaces = 20

  /// Performs an action on the lock's part of the state. `LockHost.apply` calls it.
  @discardableResult
  public static func act(
    _ action: LockAction, on state: inout some LockHost, now: Date, calendar: Calendar,
    config: LockConfig = .defaults
  ) -> CommandError? {
    switch action {
    case .finishSetup(var sleep, let home):
      guard sleep.isSleep else { return .noSleepBlock }
      guard sleep.schedule.isValid else { return .invalidSchedule }
      // Home confirmed in setup (D153): the night waits for it, as after "Only when I'm home".
      if let home {
        upsert(home, in: &state.places)
        sleep.place = home.id
      }
      state.blocks.removeAll(where: \.isSleep)
      state.blocks.insert(sleep, at: 0)
      state.setupFinishedAt = now
    case .saveBlock(var block):
      block.pauses = block.pauses.fitted(night: block.isSleep, config: config)
      if let error = validate(block, in: state, config: config) { return error }
      if let error = BlockSwitch.save(
        block, over: state.block(block.id), in: &state, now: now, calendar: calendar)
      {
        return error
      }
      let held = places(of: block.id, in: state)
      if state.runtime.active[block.id] != nil {
        state.pending[block.id] = .save(block)
      } else {
        upsert(block, in: &state.blocks)
        state.pending[block.id] = nil
      }
      forget(held, in: &state)
    case .deleteBlock(let id):
      guard state.block(id)?.isSleep != true else { return .sleepBlockCannotBeDeleted }
      if state.runtime.active[id] != nil {
        state.pending[id] = .delete
      } else {
        remove(id, from: &state)
      }
    case .savePlace(let place):
      let isNew = state.place(place.id) == nil
      if isNew && state.places.count >= maxPlaces { return .tooManyPlaces }
      if state.activeBlocks.contains(where: { $0.place == place.id }) {
        state.pendingPlaces[place.id] = place
      } else {
        movePlace(place, in: &state)
      }
    case .setHome(let place):
      return setHome(place, in: &state, now: now, calendar: calendar, config: config)
    case .useAnywhere:
      return useAnywhere(in: &state, now: now, calendar: calendar, config: config)
    case .presence(let id, let presence):
      state.presence[id] = presence
    case .location(let mode):
      // Below Always nothing was watched, so what iOS last said about each place is stale: it's
      // unknown until iOS answers again (D153, `isAtPlace`), and the places are due to be added
      // afresh. The stamp is brought to trusted time by the reconcile that follows.
      if mode == .places, state.location != .places {
        state.presence = [:]
        state.runtime.alwaysSince = now
      }
      // Below Always nothing is watched, so nothing is due; a stamp left would keep `reader` at 14.
      if mode != .places { state.runtime.alwaysSince = nil }
      state.location = mode
    case .placesRenewed:
      state.runtime.alwaysSince = nil
    case .screenTime(let allowed):
      state.screenTimeAllowed = allowed
    case .startDoor(let block):
      if let refusal = DoorRules.start(
        &state, block: block, now: now, calendar: calendar, config: config)
      {
        return .door(refusal)
      }
      // The ask is answered: once this pause ends, nothing reopens the sheet (#47).
      state.doorAskedAt = nil
      state.doorAskedFor = nil
    case .cancelDoor:
      DoorRules.cancel(&state)
      state.doorAskedAt = nil
      state.doorAskedFor = nil
    case .lockDoor:
      DoorRules.lockAgain(&state, now: now, calendar: calendar, config: config)
      state.doorAskedAt = nil
      state.doorAskedFor = nil
    case .askDoor(let at, let block):
      state.doorAskedAt = at
      state.doorAskedFor = at == nil ? nil : block
    case .turnOff(let length):
      return TurnOffRules.turnOff(
        length, &state, now: now, calendar: calendar, config: config)
    case .turnOn:
      TurnOffRules.turnOn(&state, now: now, calendar: calendar)
    }
    return nil
  }

  @discardableResult
  public static func reconcile<Host: LockHost>(
    _ state: inout Host, wall: Date, monotonic: MonotonicInstant?, calendar: Calendar,
    cause: ReconcileCause, config: Host.Config = .defaults
  ) -> Effects {
    let before = state
    let numbers = config.lock
    let clock = trustedNow(&state, wall: wall, monotonic: monotonic, config: numbers)
    let now = clock.now
    // A stamp ahead of trusted time came from a clock set forward (D141's rule for any stored
    // time): it's brought back, so a clock set back later can't make every fresh answer "old".
    if let since = state.runtime.alwaysSince, since > clock.endsBy {
      state.runtime.alwaysSince = clock.endsBy
    }
    let moment = LockMoment(
      now: now, endsBy: clock.endsBy, boot: monotonic?.bootID, calendar: calendar)
    TurnOffRules.advance(&state, now: clock.endsBy)
    state.willNoteEnds(moment, config: config)
    TurnOffRules.prune(&state, now: clock.endsBy, config: numbers)
    noteEnds(&state, now: clock.endsBy, calendar: calendar)
    state.didNoteEnds(moment, config: config)
    var active = activeOccurrences(state, now: now, calendar: calendar)
    let edited = applyPending(&state, active: active)
    let moved = state.changeHours(moment, active: active, config: config)
    if edited || moved {
      noteEnds(&state, now: clock.endsBy, calendar: calendar)
      active = activeOccurrences(state, now: now, calendar: calendar)
    }
    state.runtime.active = active
    state.didDecide(moment)
    DoorRules.advance(&state, now: now, calendar: calendar, config: numbers)
    var effects = effects(
      before: before, after: &state, wall: wall, now: now, calendar: calendar, cause: cause)
    effects.turn = WeekTurn.schedule(state, config: numbers)
    // By the clock DeviceActivity runs by: the end in real time, plus how far the wall clock is
    // ahead of it (D130), so a clock set forward doesn't wake the monitor before the end. In whole
    // minutes: the clocks drift apart by milliseconds, which mustn't re-date it every reconcile.
    let ahead = (wall.timeIntervalSince(now) / 60).rounded() * 60
    effects.hold = holdWake(state, now: now, calendar: calendar).map {
      $0.addingTimeInterval(ahead)
    }
    state.didReconcile(moment, config: config)
    return effects
  }

  // MARK: Deciding

  /// B-3: held edits of blocks that are no longer on, and held moves of places no active block uses.
  static func applyPending(_ state: inout some LockHost, active: [BlockID: Date]) -> Bool {
    var changed = false
    for (id, edit) in state.pending where active[id] == nil {
      switch edit {
      case .save(let block):
        let held = places(of: id, in: state)
        upsert(block, in: &state.blocks)
        forget(held, in: &state)
      case .delete: remove(id, from: &state)
      }
      state.pending[id] = nil
      changed = true
    }
    let usedPlaces = Set(state.blocks.filter { active[$0.id] != nil }.compactMap(\.place))
    for (id, place) in state.pendingPlaces where !usedPlaces.contains(id) {
      movePlace(place, in: &state)
      state.pendingPlaces[id] = nil
      changed = true
    }
    return changed
  }
}
