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
  /// What makes tonight different. Nil on a usual night.
  public let tonight: Changed?
  /// Daytime locks that lock apps now. One that its place keeps away isn't among them.
  public let daytime: [DaytimeOn]
  /// How many apps each daytime lock has: its own, or else the night's.
  public let daytimeApps: [UUID: Int]
  /// Daytime locks that someone skipped today. Not the ones whose hours are simply over.
  public let skippedToday: Set<UUID>
  /// Daytime locks with something saved while they were on, which starts when they end.
  public let daytimeWaiting: Set<UUID>
  /// Something saved during the lock that starts when apps unlock: new times, or a pause.
  public let waiting: Waiting?
  /// Apps are open for a while and iPhone refused the timer that locks them again, as "It's urgent"
  /// may be. They lock when the phone next asks, so nothing may promise a time.
  public let hasNoTimerToLock: Bool
  /// What locks next. Nil when nothing is set to, or the lock can't tell.
  public var next: NextLock?
  /// Hours chosen for tonight that are over before the usual lock, which doesn't come after them. Only
  /// with `.skipped`, and nil when someone really skipped tonight.
  public var hoursOver: Span?
  /// Whether the night's own lock is what's on, alone or beside daytime ones, an unlock included. False
  /// when only daytime locks are, or none, also when it can't lock its apps. Nil when the lock can't tell.
  public var isNightsOwn: Bool?

  public init(
    _ state: LockState, span: Span?, apps: Int, unlocksLeft: Int?, version: Int,
    tonight: Changed? = nil, daytime: [DaytimeOn] = [], waiting: Waiting? = nil,
    hasNoTimerToLock: Bool = false, daytimeApps: [UUID: Int] = [:], skippedToday: Set<UUID> = [],
    daytimeWaiting: Set<UUID> = [], next: NextLock? = nil, hoursOver: Span? = nil,
    isNightsOwn: Bool? = nil
  ) {
    self.next = next
    self.hoursOver = hoursOver
    self.isNightsOwn = isNightsOwn
    self.daytimeApps = daytimeApps
    self.skippedToday = skippedToday
    self.daytimeWaiting = daytimeWaiting
    self.hasNoTimerToLock = hasNoTimerToLock
    self.tonight = tonight
    self.daytime = daytime
    self.waiting = waiting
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

  /// Only daytime locks are holding, so nothing said may be about the night or sleep. When it can't
  /// tell, it's the night.
  public func isOnlyDaytime(usual: UsualHours?, at now: Date, in calendar: Calendar) -> Bool {
    guard let last = daytime.map(\.until).max() else { return false }
    if let span, span.unlock > last { return false }
    // A night locked early can end with the daytime lock, outside the night's hours.
    if case .locked(let locked) = state, locked.early || locked.undoUntil != nil { return false }
    let night = Night(containing: now, in: calendar)
    return ![night, night.adding(-1, in: calendar)].contains { night in
      guard let hours = usual?.byWeekday[night.weekday(in: calendar)],
        let span = night.span(lock: hours.lock, unlock: hours.unlock, in: calendar),
        span.contains(now)
      else { return false }
      // A night that's on would hold past a daytime lock that ends first: it was skipped or ended.
      // Unless tonight's times were changed.
      return last >= span.unlock || tonight != nil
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

public enum Changed: Codable, Sendable, Equatable {
  case byHand, later, planned, skipped
  case turnIn(with: UUID)
}

public struct DaytimeOn: Codable, Sendable, Equatable, Identifiable {
  public let id: UUID
  public let name: String
  public let until: Date

  public init(id: UUID, name: String, until: Date) {
    self.id = id
    self.name = name
    self.until = until
  }
}

public enum Waiting: Codable, Sendable, Equatable {
  case newTimes
  case pause(PauseReason, until: Date?)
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
  /// The unlock time has passed and no program has unlocked yet. Any button does, so every page shows
  /// it as unlocked and says what to do.
  case overdue(since: Date)
  /// "I need 5 minutes" was chosen. Still locked.
  case waiting(opens: Date)
  /// It always locks again by itself.
  case unlocked(UnlockKind, locksAgain: Date)

  public enum Missing: String, Codable, Sendable { case access, apps, times }
  public enum Fault: String, Codable, Sendable {
    case accessOff, appsGone, timersRefused
    /// The lock can't use its own files, so it can't know what to lock or when.
    case filesUnusable
  }
}

public struct Locked: Codable, Sendable, Equatable {
  public let since: Date
  /// By their own tap, before the usual time.
  public let early: Bool
  /// Until when "Undo" works. Nil when there's nothing to undo.
  public let undoUntil: Date?
  /// The last hour before the unlock time, when "I'm up" unlocks until tonight.
  public let morning: Bool

  /// For an early lock: when apps lock again if it's ended. Nil when it isn't early, or the lock
  /// doesn't say.
  public let locksAgain: Date?

  public init(
    since: Date, early: Bool = false, undoUntil: Date? = nil, morning: Bool = false,
    locksAgain: Date? = nil
  ) {
    self.locksAgain = locksAgain
    self.since = since
    self.early = early
    self.undoUntil = undoUntil
    self.morning = morning
  }
}

public enum UnlockKind: String, Codable, Sendable { case urgent, fiveMinutes }
public enum PauseReason: String, Codable, Sendable { case chosen, ill, away }
