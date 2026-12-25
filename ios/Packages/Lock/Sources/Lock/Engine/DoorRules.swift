import Foundation

/// The pause (D67, with D-3, D-4, D-7 and D31 kept), per block (D136): each block has its own
/// weekly supply, wait and minutes, and a pause lifts only its block. One at a time, across every
/// block.
public enum DoorRules {
  public enum Refusal: Error, Equatable, Sendable {
    case notBlocked, alreadyOpen, noneLeft
    /// The block allows none (D136).
    case noPauses
  }

  /// The block a pause would be for: `asked` while it's on, else of the blocks on that allow
  /// pauses the night first, else the night or the first on.
  public static func target(
    _ state: some LockHost, asked: BlockID?, config: LockConfig = .defaults
  ) -> Block? {
    let on = state.activeBlocks
    if let asked, let block = on.first(where: { $0.id == asked }) { return block }
    let allowed = on.filter { $0.pauseRule(config).allowed }
    return allowed.first(where: \.isSleep) ?? allowed.first ?? on.first(where: \.isSleep)
      ?? on.first
  }

  /// Only while its block is on, one at a time, while the block has pauses left this week.
  static func start(
    _ state: inout some LockHost, block asked: BlockID?, now: Date, calendar: Calendar,
    config: LockConfig
  ) -> Refusal? {
    guard state.isBlocking else { return .notBlocked }
    guard let block = target(state, asked: asked ?? state.doorAskedFor, config: config),
      asked.map({ $0 == block.id }) ?? true
    else { return .notBlocked }
    guard state.door == nil else { return .alreadyOpen }
    let rule = block.pauseRule(config)
    guard rule.allowed else { return .noPauses }
    guard state.pausesLeft(block, now: now, calendar: calendar, config: config) > 0 else {
      return .noneLeft
    }
    state.door = Door(block: block.id, rule: rule, at: now)
    return nil
  }

  /// D-3: cancelling during the wait costs nothing.
  static func cancel(_ state: inout some LockHost) {
    if state.door?.phase == .waiting { state.door = nil }
  }

  /// D-4: within the regret time, the pause comes back to its block.
  static func lockAgain(
    _ state: inout some LockHost, now: Date, calendar: Calendar, config: LockConfig
  ) {
    guard let door = state.door else { return }
    if door.phase == .open, let regretEnd = door.regretEndsAt(config), now <= regretEnd,
      let id = state.charged(door)
    {
      rollWeek(&state, now: now, calendar: calendar, config: config)
      var supply = state.supply(id)
      supply.spent = max(0, supply.spent - 1)
      supply.used = max(0, supply.used - 1)
      state.supplies[id] = supply
    }
    state.door = nil
  }

  /// Run by every reconcile after the blocks are decided. Opens a pause whose wait is over (D-3),
  /// closes one whose minutes are up (D31), and ends one whose block is no longer on (one from
  /// before D136: when no block is on).
  static func advance(
    _ state: inout some LockHost, now: Date, calendar: Calendar, config: LockConfig
  ) {
    rollWeek(&state, now: now, calendar: calendar, config: config)
    guard var door = state.door else { return }
    let on = door.block.map { state.runtime.active[$0] != nil } ?? state.isBlocking
    guard on else {
      state.door = nil
      return
    }
    if door.phase == .waiting, now >= door.waitEndsAt {
      door.openedAt = now
      // From the planned end of the wait, so the expiry is the moment the DeviceActivity warning fires.
      door.expiresAt = door.waitEndsAt.addingTimeInterval(TimeInterval(door.length(config) * 60))
      if let id = state.charged(door) {
        var supply = state.supply(id)
        supply.week =
          supply.week ?? UnlockSupply.week(containing: now, calendar: calendar, config: config)
        supply.spent += 1
        supply.used += 1
        state.supplies[id] = supply
      }
      // Only the night's pauses count against its buffers: a day block's never moves the night
      // (D136).
      if door.block == nil || door.block == state.sleepBlock?.id {
        state.nightPauseOpened(
          askedAt: door.waitEndsAt.addingTimeInterval(-TimeInterval(door.wait(config))),
          calendar: calendar)
      }
    }
    state.door = (door.expiresAt.map { now >= $0 } ?? false) ? nil : door
  }

  /// A new week starts with nothing spent, for every block: unused pauses don't carry over (D67).
  /// A block without a supply yet gets one, so each is keyed by the week it counts.
  static func rollWeek(
    _ state: inout some LockHost, now: Date, calendar: Calendar, config: LockConfig
  ) {
    let week = UnlockSupply.week(containing: now, calendar: calendar, config: config)
    for block in state.blocks where state.supplies[block.id] == nil {
      state.supplies[block.id] = UnlockSupply()
    }
    for (id, supply) in state.supplies where supply.week.map({ week > $0 }) ?? true {
      var next = supply
      next.spent = supply.spent(now: now, calendar: calendar, config: config)
      next.week = week
      state.supplies[id] = next
    }
  }

  /// The pause's DeviceActivity interval: its minutes and a little more to back the warning up,
  /// never under the platform's minimum. The warning, at its minutes, ends it (D31).
  public static func intervalMinutes(_ door: Door, config: LockConfig) -> Int {
    max(door.length(config) + config.door.backupMinutes, TimeWindow.minimumMinutes)
  }
}
