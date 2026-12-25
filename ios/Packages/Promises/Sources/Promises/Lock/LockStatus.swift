import Foundation

/// What the lock is doing. The one answer every page, widget and message gets, so no two can disagree.
public struct LockStatus: Codable, Sendable, Equatable {
  public let state: LockState
  /// The next lock, or the one that's on. Nil when nothing is set to lock.
  public let span: Span?
  /// How many apps are chosen.
  public let apps: Int
  /// 5-minute unlocks left this week. Nil is no limit.
  public let unlocksLeft: Int?
  /// The version of the lock that decided this. Every night records it.
  public let version: Int

  public init(_ state: LockState, span: Span?, apps: Int, unlocksLeft: Int?, version: Int) {
    self.state = state
    self.span = span
    self.apps = apps
    self.unlocksLeft = unlocksLeft
    self.version = version
  }

  /// Whether chosen apps are shut right now. The 5 minutes of an unlock are not locked.
  public var isLocked: Bool {
    switch state {
    case .locked, .waiting: true
    default: false
    }
  }

  /// Whether the night has begun, an unlock included. Nothing new is said or sold while it's true.
  public var isNight: Bool {
    switch state {
    case .locked, .waiting, .unlocked, .due: true
    default: false
    }
  }
}

public enum LockState: Codable, Sendable, Equatable {
  case notSetUp(Missing)
  /// It was working and now it can't lock.
  case broken(Fault)
  case open
  /// Not tonight. `span` is the next lock after it.
  case skipped
  /// Until nil is "until I turn it back on".
  case paused(PauseReason, until: Date?)
  /// "Only at home" is on, and they aren't.
  case away
  /// The lock time has passed and no program has recorded a lock. Nothing may say "locked" here.
  case due
  case locked(Locked)
  /// "I need 5 minutes" was chosen. Still locked.
  case waiting(opens: Date)
  /// It always locks again by itself.
  case unlocked(UnlockKind, locksAgain: Date)

  public enum Missing: String, Codable, Sendable { case access, apps, times }
  public enum Fault: String, Codable, Sendable { case accessOff, appsGone, timersRefused }
}

public struct Locked: Codable, Sendable, Equatable {
  public let since: Date
  /// By their own tap, before the usual time.
  public let early: Bool
  /// Until when "Undo" works. Nil when there's nothing to undo.
  public let undoUntil: Date?
  /// The last hour before the unlock time, when "I'm up" unlocks until tonight.
  public let morning: Bool

  public init(since: Date, early: Bool = false, undoUntil: Date? = nil, morning: Bool = false) {
    self.since = since
    self.early = early
    self.undoUntil = undoUntil
    self.morning = morning
  }
}

public enum UnlockKind: String, Codable, Sendable { case urgent, fiveMinutes }
public enum PauseReason: String, Codable, Sendable { case chosen, ill, away }
