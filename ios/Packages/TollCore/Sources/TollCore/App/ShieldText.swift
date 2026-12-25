import Foundation

/// What the block screen says (spec §7, D32), for the block that names the app, with that block's
/// own pauses (D136). A snapshot: decided here, tested, and only laid out by the extension.
public struct ShieldText: Equatable, Sendable {
  public var title: String
  /// Why it's blocked, then the pauses left this week: the supply shows wherever a pause is offered.
  public var subtitle: String
  /// "Use a pause", dropped at 0 left, for a block that allows none (#47, D67, D136), and for an
  /// app more than one block locks (D142).
  public var offersDoor: Bool
  /// What the block screen's picture draws (#75): the block's symbol, and the pauses as dots.
  public var kind: Block.Kind
  public var unlocksLeft: Int
  /// 0 when the state couldn't be read, the block allows none, or more than one block locks the
  /// app: no dots.
  public var unlocksMax: Int

  /// `state` is nil when the shared file couldn't be read. `site`: the shield is over a website,
  /// which isn't "this app" (the audit). It says why only for a block it knows is on; otherwise
  /// "This app is blocked.", since "for the night" at 4 pm was the wrong reason (#218, D127). A
  /// block whose end has passed isn't on: a shield the morning's wakes missed never claims a time
  /// gone by (B-4, D130). `locking`: the blocks locking the app now (`blocksLocking`); with more
  /// than one, it names them all, until the last one's end, and offers no pause (D142).
  public init(
    state: DuskState?, block: Block?, locking: [Block] = [], now: Date,
    calendar: Calendar = .current, config: TollConfig = .defaults, site: Bool = false
  ) {
    if let state, locking.count > 1 {
      self = Self(
        locking: locking, state: state, shown: block, now: now, calendar: calendar, site: site)
      return
    }
    let end = block.flatMap { block in state?.runtime.active[block.id] }.flatMap {
      $0 > now ? $0 : nil
    }
    let on = end == nil ? nil : block
    title = end.map { Copy.Shield.title(until: Copy.time($0, in: calendar)) } ?? Copy.Shield.title
    kind = on?.kind ?? .sleep
    let blocked = site ? Copy.Shield.siteBlocked : Copy.Shield.blocked
    guard let state else {
      // The sheet the button opens says so if none are left (D47), so it stays.
      offersDoor = true
      unlocksLeft = 0
      unlocksMax = 0
      subtitle = blocked
      return
    }
    // The block named, or with none the night: the supply a pause from here would come from.
    let source = block ?? state.sleepBlock
    let weekly = source?.pauseRule(config.lock).weekly ?? 0
    let left =
      source.map { state.pausesLeft($0, now: now, calendar: calendar, config: config.lock) } ?? 0
    offersDoor = left > 0
    unlocksLeft = left
    unlocksMax = weekly
    let refill = UnlockSupply.refill(after: now, calendar: calendar, config: config.lock)
    let supply =
      weekly == 0
      ? Copy.Shield.noPauses
      : left > 0
        ? Copy.Shield.pauses(left, of: weekly)
        : Copy.Shield.noneLeft(back: Copy.Door.refillDay(refill, now: now, in: calendar))
    let why =
      switch on {
      case nil: blocked
      case let block? where block.isSleep:
        site ? Copy.Shield.siteSubtitle : Copy.Shield.subtitle
      case let block?: site ? Copy.Shield.siteBlockOn(block.name) : Copy.Shield.blockOn(block.name)
      }
    subtitle = "\(why) \(supply)"
  }

  /// What ShieldConfig shows for the app on screen, from the active blocks naming it
  /// (`Blocklist.blocks`): the one locking it, or every one when more than one does (D142).
  public init(
    state: DuskState?, naming ids: [BlockID], now: Date, calendar: Calendar = .current,
    config: TollConfig = .defaults, site: Bool = false
  ) {
    self.init(
      state: state, block: state?.shieldBlock(naming: ids, now: now),
      locking: state?.blocksLocking(naming: ids, now: now) ?? [], now: now, calendar: calendar,
      config: config, site: site)
  }

  /// More than one block locks the app (D142): their names with the night last, locked until the
  /// last of their ends, no pause and no dots. The shown block's symbol stays.
  private init(
    locking: [Block], state: DuskState, shown: Block?, now: Date, calendar: Calendar, site: Bool
  ) {
    let last = locking.compactMap { state.runtime.active[$0.id] }.filter { $0 > now }.max()
    title = last.map { Copy.Shield.title(until: Copy.time($0, in: calendar)) } ?? Copy.Shield.title
    kind = (locking.first { $0.id == shown?.id } ?? locking.first)?.kind ?? .sleep
    let names =
      locking.filter { !$0.isSleep }.map(\.name)
      + (locking.contains(where: \.isSleep) ? [Copy.Shield.yourNight] : [])
    subtitle = Copy.Shield.lockedByMore(names, site: site)
    offersDoor = false
    unlocksLeft = 0
    unlocksMax = 0
  }
}
