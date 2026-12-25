import Foundation

/// Minutes the night's lock starts before its hours and ends after them. The lock doesn't know why.
public struct NightMargins: Hashable, Sendable {
  public var before: Int
  public var after: Int

  public init(before: Int = 0, after: Int = 0) {
    self.before = before
    self.after = after
  }

  public static let none = NightMargins()
}

/// What keeps a `SavedLock`, and what the rules run on. The lock by itself is one, with every default
/// below. The app's whole state is another, for as long as the features from before the parts share
/// its file: each has its moment in a reconcile, and the lock never learns what it does there. When
/// the last of them goes, only `SavedLock` is left.
public protocol LockHost: Sendable {
  associatedtype Command: Sendable
  associatedtype Config: LockConfigured

  init()
  var lock: SavedLock { get set }

  /// Nil while anything may lock. Otherwise the moment that stopped: a lock begun before it runs to
  /// its end, and nothing begins after.
  var closedSince: Date? { get }
  /// The night's margins in force now.
  var margins: NightMargins { get }
  /// The margins a night ran with, or will, by the day it starts.
  func margins(forNight night: Date) -> NightMargins

  mutating func apply(_ command: Command, now: Date, calendar: Calendar, config: Config)
    -> CommandError?

  // A reconcile's moments, in order.

  /// Before any end is noted.
  mutating func willNoteEnds(_ moment: LockMoment, config: Config)
  /// The ends up to now are noted; nothing is decided yet.
  mutating func didNoteEnds(_ moment: LockMoment, config: Config)
  /// What's on is known by the hours so far: a change to the night's hours that waited for it to end
  /// goes in here. True when the hours moved, and it's all decided again.
  mutating func changeHours(_ moment: LockMoment, active: [BlockID: Date], config: Config) -> Bool
  /// What's on now is decided.
  mutating func didDecide(_ moment: LockMoment)
  /// A pause of the night's block opened, asked for at this time.
  mutating func nightPauseOpened(askedAt: Date, calendar: Calendar)
  /// Everything is decided, the effects too.
  mutating func didReconcile(_ moment: LockMoment, config: Config)
}

/// When a reconcile decides, by trusted time.
public struct LockMoment: Sendable {
  public var now: Date
  /// The latest an end may be noted by: behind `now` while the clock is found set forward (D130).
  public var endsBy: Date
  public var boot: String?
  public var calendar: Calendar
}

extension LockHost {
  public var closedSince: Date? { nil }
  public var margins: NightMargins { .none }
  public func margins(forNight night: Date) -> NightMargins { .none }
  public mutating func willNoteEnds(_ moment: LockMoment, config: Config) {}
  public mutating func didNoteEnds(_ moment: LockMoment, config: Config) {}
  public mutating func changeHours(
    _ moment: LockMoment, active: [BlockID: Date], config: Config
  ) -> Bool { false }
  public mutating func didDecide(_ moment: LockMoment) {}
  public mutating func nightPauseOpened(askedAt: Date, calendar: Calendar) {}
  public mutating func didReconcile(_ moment: LockMoment, config: Config) {}

  public var mayLock: Bool { closedSince == nil }

  /// The night's block as it runs, its margins included. Its stored hours are sleep, bed to wake;
  /// every rule about when it's on reads these.
  public var lockSleep: Block? { lock.sleepBlock.map(locking) }
  /// Every block as it runs.
  public var lockBlocks: [Block] { lock.blocks.map(locking) }

  public func locking(_ block: Block) -> Block {
    let margins = margins
    guard block.isSleep, margins.before > 0 || margins.after > 0 else { return block }
    var running = block
    running.schedule = block.schedule.locking(before: margins.before, after: margins.after)
    return running
  }

  public func block(_ id: BlockID) -> Block? { lock.blocks.first { $0.id == id } }
  public func place(_ id: PlaceID?) -> Place? {
    id.flatMap { id in lock.places.first { $0.id == id } }
  }

  /// A block may be shown as on: it may lock, or it began before that stopped and is running out
  /// (D141).
  public func runs(_ block: BlockID) -> Bool { mayLock || lock.runtime.active[block] != nil }
  /// Turned off now, as a screen says it (D141): the reconcile that ends it at `until` may not have
  /// run yet.
  public func off(at now: Date) -> DuskOff? {
    lock.offs.inForce.flatMap { $0.holds(at: now) ? $0 : nil }
  }
}

extension SavedLock: LockHost {
  public var lock: SavedLock {
    get { self }
    set { self = newValue }
  }

  public mutating func apply(
    _ command: LockAction, now: Date, calendar: Calendar, config: LockConfig
  ) -> CommandError? {
    Engine.act(command, on: &self, now: now, calendar: calendar, config: config)
  }
}
