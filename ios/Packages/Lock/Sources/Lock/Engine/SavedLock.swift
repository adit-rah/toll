import Foundation

/// Everything the lock keeps between wakes, as `state.json` holds it. A field's JSON key is its name.
/// Whoever writes the file adds its own keys beside these (`LockHost`), and owns its schema.
public struct SavedLock: Codable, Hashable, Sendable {
  public var blocks: [Block] = []
  public var places: [Place] = []
  public var presence: [PlaceID: Presence] = [:]
  public var location = LocationMode.places
  /// Edits to a block that was active when they were made; applied when it ends (B-3).
  public var pending: [BlockID: PendingEdit] = [:]
  /// Moves of a place an active block uses; applied when no active block uses it (B-3).
  public var pendingPlaces: [PlaceID: Place] = [:]
  public var door: Door?
  /// When a pause was last asked for, on the block screen or in the app; the app opens the pause sheet
  /// if it is recent.
  public var doorAskedAt: Date?
  /// The block it was asked for (D136): the block screen's app's, or the one it was tapped on. Nil:
  /// the sheet picks.
  public var doorAskedFor: BlockID?
  /// Each block's pauses this week, by block (D136). The pool shared before became the night's.
  public var supplies: [BlockID: UnlockSupply] = [:]
  public var setupFinishedAt: Date?
  /// Screen Time access as the app last read it; nil until it has. Extensions can't read it, so they
  /// log what the app saw, and a night with it off is recorded as such (#60).
  public var screenTimeAllowed: Bool?
  /// Turned off by the person (D141), oldest first: the one in force has no `ended`. Ended ones stay
  /// a while, for the nights' records. One that can't be read is dropped: an unreadable file never
  /// means off.
  public var offs: [DuskOff] = []
  public var runtime = RuntimeState()

  public init() {}

  public enum PendingEdit: Codable, Hashable, Sendable {
    case save(Block)
    case delete
  }

  public var sleepBlock: Block? { blocks.first(where: \.isSleep) }
  public var isBlocking: Bool { !runtime.active.isEmpty }
  public var activeBlocks: [Block] { blocks.filter { runtime.active[$0.id] != nil } }

  /// The oldest schema of `state.json` that may write over what the lock keeps here now, or nil when
  /// any may: a build below it would misread this, or drop it to harm.
  public var reader: Int? {
    // A build before D153 would drop the renewal due and take iOS's stale answers about places:
    // a morning "away" could lift a night locked at home. Only for the moments it's due.
    if runtime.alwaysSince != nil { return 14 }
    // A build before D151 takes the night's days for its evenings: it would show a bed after
    // midnight on the wrong nights, save it so, and this build would move it a second day.
    // A held edit counts too, here and below: it's the person's.
    let all = blocks + pending.values.compactMap(\.block)
    if all.filter(\.isSleep).contains(where: \.schedule.hasRefiledNight) { return 13 }
    // A build before D141 would lock the nights the person turned the lock off for, and write over
    // the turn off, so it would stay on after this build came back.
    if offs.inForce != nil { return 11 }
    // A build before D140 would lock a kept-open app with the rest of its category: a ride or a
    // medical app the person needs at night.
    if all.contains(where: { $0.keptOpenCount > 0 }) { return 10 }
    // A build before D136 would give every block the shared three again: a night set to none
    // would offer pauses.
    if all.contains(where: { $0.pauses != Block.Pauses() }) { return 9 }
    return nil
  }
}

/// What reconcile keeps between runs.
public struct RuntimeState: Codable, Hashable, Sendable {
  /// Active blocks and the end of the occurrence each is on for. The block screen reads it.
  public var active: [BlockID: Date] = [:]
  /// Each block's latest occurrence end seen; a block only starts for an occurrence that began after
  /// it (B-4).
  public var lastEnd: [BlockID: Date] = [:]
  /// Wall clock minus monotonic clock, renewed whenever a reconcile starts with nothing active (D12).
  public var clockAnchor: ClockAnchor?
  /// The windows the DeviceActivity schedules were last set to, so they are only replaced on a change.
  public var scheduledWindows: [TimeWindow]?
  /// The wait end of the pause whose schedule was started, so it is started once and stopped once.
  public var scheduledDoor: Date?
  /// The clock was set forward: the anchor it was set from, kept until the clock comes back or
  /// real time catches up, so no night end it never reached is noted (D130).
  public var clockJump: ClockJump?
  /// Always was given after being short of it, at this trusted time, and the places iOS kept
  /// unwatched below Always haven't been added afresh yet (D153): their kept answers are stale.
  /// Set by `.location(.places)`, cleared by `.placesRenewed` once the app has renewed them; while
  /// it's set, a launch renews them again.
  public var alwaysSince: Date?

  public init() {}
}

/// The anchor from before a forward jump of the clock, and the time the clock was found at.
public struct ClockJump: Codable, Hashable, Sendable {
  public var from: ClockAnchor
  public var to: Date

  public init(from: ClockAnchor, to: Date) {
    self.from = from
    self.to = to
  }
}

/// Ties the wall clock to the monotonic clock within one boot.
public struct ClockAnchor: Codable, Hashable, Sendable {
  public var bootID: String
  public var offset: TimeInterval

  public init(bootID: String, offset: TimeInterval) {
    self.bootID = bootID
    self.offset = offset
  }

  init(wall: Date, monotonic: MonotonicInstant) {
    self.init(
      bootID: monotonic.bootID, offset: wall.timeIntervalSinceReferenceDate - monotonic.seconds)
  }

  func now(_ monotonic: MonotonicInstant?) -> Date? {
    guard let monotonic, monotonic.bootID == bootID else { return nil }
    return Date(timeIntervalSinceReferenceDate: offset + monotonic.seconds)
  }
}
