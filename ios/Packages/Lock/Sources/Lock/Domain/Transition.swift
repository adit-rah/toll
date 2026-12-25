import Foundation

/// Why a reconcile ran (B-5, B-6). Raw values are what the log file holds.
public enum ReconcileCause: String, Codable, Sendable, CaseIterable {
  case launch, foreground
  case windowStart, windowEnd, sweepStart, sweepEnd
  /// The monitor's daily wake just after noon; on Monday it judges the week (#127).
  case weekTurn
  case arrived, left
  case edit, entitlement, permission
  /// The block screen's "Never mind": the one tap that counts as being stopped (D24).
  case blockScreen
  /// The block screen's "Unlock in Dusk" (D32); older logs wrote these as `blockScreen` too.
  case doorAsked
  /// "Use a pause" on an app more than one block locks (D142): nothing was asked, so it counts
  /// neither as a stop nor as a pause asked for. A build before D142 drops these lines.
  case doorRefused
  case doorChosen, doorCancelled, doorLocked, doorStart, doorEnd
  /// A helper before bed was opened (D80): the night record's private `helper` reads these.
  case helperList, helperBreathe, helperWords

  /// Opening a helper changes nothing about the lock; the log only keeps when it was.
  public var isHelper: Bool { [.helperList, .helperBreathe, .helperWords].contains(self) }
}

/// One line of the transition log (B-6): when, why, and the state that resulted.
public struct Transition: Codable, Hashable, Sendable {
  public var at: Date
  public var cause: ReconcileCause
  public var blockOn: Bool
  /// False when a wake left the block as it was; kept so missed and late callbacks show in the log.
  public var changed: Bool
  public var home: Bool?
  public var inWindow: Bool
  public var entitled: Bool
  /// The door after this reconcile, nil when there is none.
  public var door: Door.Phase?
  /// The block that door is for (D136); nil in lines from before, when a pause lifted every block.
  public var doorBlock: BlockID?
  /// The blocks on after this reconcile; nil in lines written before blocks (D29).
  public var active: [BlockID]?
  /// Screen Time access as the app last read it; false means nothing could block, whatever `active`
  /// says. Nil in older lines and before the app has read it (#60).
  public var screenTime: Bool?
  /// The blocks on, before or after this reconcile, by an end given in another time zone (D148);
  /// nil when none, as in every line in one zone and from before it.
  public var heldElsewhere: [BlockID]?
  /// The version of the lock that wrote this line (`LockVersion`); nil in lines from before it was
  /// kept.
  public var version: Int?

  public init(
    at: Date, cause: ReconcileCause, blockOn: Bool, changed: Bool, home: Bool?, inWindow: Bool,
    entitled: Bool, door: Door.Phase? = nil, active: [BlockID]? = nil, screenTime: Bool? = nil,
    doorBlock: BlockID? = nil, heldElsewhere: [BlockID]? = nil, version: Int? = nil
  ) {
    self.at = at
    self.cause = cause
    self.blockOn = blockOn
    self.changed = changed
    self.home = home
    self.inWindow = inWindow
    self.entitled = entitled
    self.door = door
    self.active = active
    self.screenTime = screenTime
    self.doorBlock = doorBlock
    self.heldElsewhere = heldElsewhere
    self.version = version
  }

  /// A pause is open after this line that lifts this block: its own, or one from before D136,
  /// which lifted every block.
  public func pauses(_ block: BlockID?) -> Bool {
    door == .open && (doorBlock == nil || doorBlock == block)
  }

  /// The door on this line is this block's, or from before D136.
  public func doorIs(_ block: BlockID?) -> Bool { doorBlock == nil || doorBlock == block }
}
