import Foundation

/// The application layer's core (docs/architecture.md). `apply` turns a command into state;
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

  @discardableResult
  public static func apply(
    _ command: Command, to state: inout DuskState, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) -> CommandError? {
    switch command {
    case .finishSetup(var sleep, let home, let trialStart, let fit):
      guard sleep.isSleep else { return .noSleepBlock }
      guard sleep.schedule.isValid else { return .invalidSchedule }
      // Home confirmed in setup (D153): the night waits for it, as after "Only when I'm home".
      if let home {
        upsert(home, in: &state.places)
        sleep.place = home.id
      }
      state.blocks.removeAll(where: \.isSleep)
      state.blocks.insert(sleep, at: 0)
      state.trial.start = state.trial.start ?? trialStart
      // A new install locks a gap before sleep from its first night (D76), and the buffer after
      // waking it chose (#144).
      if state.setupFinishedAt == nil {
        (state.gap, state.after) =
          fit.map { Fit.install($0, config: config) }
          ?? (.newInstall(config), .none(target: config.after.target))
        state.health = fit?.health ?? false
      }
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
    case .dismissCard(let card):
      switch card {
      // Monday's card is this week's; next week's change shows again.
      case .gapWeek: GapRules.seen(&state)
      case .gapOffer: state.gap.offered = false
      default: state.dismissedCards.insert(card.rawValue)
      }
    case .putAwayLastNight(let night):
      state.lastNightSeen = night
    case .gap(let setting):
      GapRules.set(setting, &state, now: now, calendar: calendar, config: config)
    case .keepGap:
      GapRules.keep(&state, now: now, calendar: calendar, config: config)
    case .buffer(let side, let setting, let target):
      GapRules.set(
        side, setting, target: target, &state, now: now, calendar: calendar, config: config)
    case .fit(let fit):
      return Fit.apply(fit, to: &state, now: now, calendar: calendar, config: config)
    case .health(let health):
      state.health = health
    case .helpers(let helpers):
      state.helpers = helpers
      state.helpers.breathMinutes = helpers.breath(config)
    case .headsUp(let on):
      HeadsUp.choose(on, in: &state)
    case .settleHeadsUp(let permission):
      HeadsUp.settle(permission, in: &state)
    case .dawn(let change):
      DawnRules.apply(change, to: &state, now: now, calendar: calendar, config: config)
    case .timing(let on):
      state.timing.on = on
    case .hold(let hold, let generator):
      TimingRules.choose(
        hold, generator: generator, &state, now: now, calendar: calendar, config: config)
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
      if !allowed, state.setupFinishedAt != nil {
        state.gap.tally.screenTimeOff = true
        state.after.tally.screenTimeOff = true
      }
    case .trialStart(let start):
      state.trial.start = state.trial.start.map { min($0, start) } ?? start
    case .purchased(let purchased):
      state.trial.purchased = purchased
    case .store(let reading):
      StoreReading.apply(reading, to: &state.trial, now: now, config: config)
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
    case .flow(let id, let version, let outcome):
      for next in Flows.record(id, version: version, outcome, in: &state, now: now, config: config)
      {
        _ = apply(next, to: &state, now: now, calendar: calendar, config: config)
      }
    case .turnOff, .turnOn:
      return TurnOffRules.apply(command, to: &state, now: now, calendar: calendar, config: config)
    }
    return nil
  }

  @discardableResult
  public static func reconcile(
    _ state: inout DuskState, wall: Date, monotonic: MonotonicInstant?, calendar: Calendar,
    cause: ReconcileCause, config: TollConfig = .defaults
  ) -> Effects {
    let before = state
    let clock = trustedNow(&state, wall: wall, monotonic: monotonic, config: config)
    let now = clock.now
    // A stamp ahead of trusted time came from a clock set forward (D141's rule for any stored
    // time): it's brought back, so a clock set back later can't make every fresh answer "old".
    if let since = state.runtime.alwaysSince, since > clock.endsBy {
      state.runtime.alwaysSince = clock.endsBy
    }
    HeadsUp.note(&state, now: now)
    TurnOffRules.advance(&state, now: clock.endsBy, config: config)
    Trial.advance(&state, now: clock.endsBy, calendar: calendar, config: config)
    SkipRules.mark(&state, now: clock.endsBy, calendar: calendar, config: config)
    TurnOffRules.prune(&state, now: clock.endsBy, config: config)
    noteEnds(&state, now: clock.endsBy, calendar: calendar)
    GapRules.advance(&state, now: now, calendar: calendar, config: config)
    var active = activeOccurrences(state, now: now, calendar: calendar)
    let edited = applyPending(&state, active: active)
    let gapChanged = GapRules.applyHeld(&state, active: active, now: now, calendar: calendar)
    let timed = TimingRules.advance(&state, now: now, calendar: calendar, config: config)
    if edited || gapChanged || timed {
      noteEnds(&state, now: clock.endsBy, calendar: calendar)
      active = activeOccurrences(state, now: now, calendar: calendar)
    }
    state.runtime.active = active
    GapRules.tally(&state, now: now, calendar: calendar)
    DoorRules.advance(&state, now: now, calendar: calendar, config: config)
    var effects = effects(
      before: before, after: &state, wall: wall, now: now, calendar: calendar, cause: cause)
    effects.turn = WeekTurn.schedule(state, config: config)
    // By the clock DeviceActivity runs by: the end in real time, plus how far the wall clock is
    // ahead of it (D130), so a clock set forward doesn't wake the monitor before the end. In whole
    // minutes: the clocks drift apart by milliseconds, which mustn't re-date it every reconcile.
    let ahead = (wall.timeIntervalSince(now) / 60).rounded() * 60
    effects.hold = holdWake(state, now: now, calendar: calendar).map {
      $0.addingTimeInterval(ahead)
    }
    HeadsUp.mark(&state, now: now, calendar: calendar, config: config)
    return effects
  }

  // MARK: Deciding

  /// B-3: held edits of blocks that are no longer on, and held moves of places no active block uses.
  static func applyPending(_ state: inout DuskState, active: [BlockID: Date]) -> Bool {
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

  // MARK: Effects

  static func effects(
    before: DuskState, after state: inout DuskState, wall: Date, now: Date, calendar: Calendar,
    cause: ReconcileCause
  ) -> Effects {
    // Each block's shield in its own store (D136): a pause lifts only its block's, so an app that
    // another block that's on holds stays blocked. Reconcile puts it back when the pause ends.
    let stores = state.blocks.map { block in
      state.runtime.active[block.id] != nil && !state.isPaused(block.id) ? block.apps : nil
    }
    // Beside each, what its block keeps open inside its categories (D140).
    let kept = zip(state.blocks, stores).map { block, store in store == nil ? nil : block.keepsOpen
    }
    // Off after the free nights, nothing runs: no schedule wakes the monitor and no place is
    // watched, until the purchase brings them back (P-3, D130).
    // A block begun in the free nights runs to its end, its wakes with it (D141).
    let entitled = state.trial.entitled || !state.runtime.active.isEmpty
    var effects = Effects(
      shield: ShieldPlan(
        stores: stores, keptOpen: kept.contains { $0 != nil } ? kept : []),
      places: PlaceRefill.watched(state))
    let windows = entitled ? scheduledWindows(state.lockBlocks) : []
    // The app also hands them over at launch and foreground, so schedules iOS dropped (Screen Time
    // access removed and given back, a restore) are put back with the hours unchanged (D130).
    if state.runtime.scheduledWindows != windows || checkCauses.contains(cause) {
      state.runtime.scheduledWindows = windows
      effects.windows = windows
    }
    // Compared with what was scheduled, not with the state before: the command that opened the door
    // ran just before this reconcile.
    if let door = state.door, state.runtime.scheduledDoor != door.waitEndsAt {
      state.runtime.scheduledDoor = door.waitEndsAt
      effects.door = .start(door)
    } else if state.door == nil, state.runtime.scheduledDoor != nil {
      state.runtime.scheduledDoor = nil
      effects.door = .stop
    }
    let changed =
      Set(before.runtime.active.keys) != Set(state.runtime.active.keys)
      || before.door?.phase != state.door?.phase
    if changed || !quietCauses.contains(cause) {
      let sleepPlace = state.sleepBlock?.place
      let elsewhere = heldElsewhere(before: before, after: state, calendar: calendar)
      effects.log = Transition(
        at: wall, cause: cause, blockOn: state.isBlocking, changed: changed,
        home: sleepPlace.flatMap { state.presence[$0]?.isInside },
        inWindow: state.lockSleep?.schedule.occurrence(containing: now, calendar: calendar) != nil,
        entitled: state.trial.entitled, door: state.door?.phase,
        active: state.runtime.active.keys.sorted(), screenTime: state.screenTimeAllowed,
        doorBlock: state.door?.block, heldElsewhere: elsewhere.isEmpty ? nil : elsewhere)
    }
    return effects
  }

  /// One schedule per distinct window across the blocks that are on, in a fixed order.
  static func scheduledWindows(_ blocks: [Block]) -> [TimeWindow] {
    Array(Set(blocks.filter(\.isOn).flatMap(\.schedule.windows)))
      .sorted {
        ($0.start.minuteOfDay, $0.end.minuteOfDay) < ($1.start.minuteOfDay, $1.end.minuteOfDay)
      }
  }
}
