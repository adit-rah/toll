import Foundation

/// What must be done outside the state after a reconcile: the shield, the schedules, the places,
/// the log line (docs/architecture.md, "Effects are data").
extension Engine {
  static func effects<Host: LockHost>(
    before: Host, after state: inout Host, wall: Date, now: Date, calendar: Calendar,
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
    let entitled = state.mayLock || !state.runtime.active.isEmpty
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
        entitled: state.mayLock, door: state.door?.phase,
        active: state.runtime.active.keys.sorted(), screenTime: state.screenTimeAllowed,
        doorBlock: state.door?.block, heldElsewhere: elsewhere.isEmpty ? nil : elsewhere,
        version: LockVersion.current)
    }
    return effects
  }

  /// One schedule per distinct window across the blocks that are on, in a fixed order.
  public static func scheduledWindows(_ blocks: [Block]) -> [TimeWindow] {
    Array(Set(blocks.filter(\.isOn).flatMap(\.schedule.windows)))
      .sorted {
        ($0.start.minuteOfDay, $0.end.minuteOfDay) < ($1.start.minuteOfDay, $1.end.minuteOfDay)
      }
  }
}
