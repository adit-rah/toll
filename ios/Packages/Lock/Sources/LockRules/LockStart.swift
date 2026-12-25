import Foundation
import Promises

/// What the lock begins with for someone who had the one before it. The app reads the old files and
/// fills this in.
public struct LockStart: Equatable, Sendable {
  public var usual: UsualHours?
  public var rules: NightRules
  public var apps: AppChoice
  /// They arrive turned off.
  public var daytime: [DaytimeLock]
  /// For daytime locks with other apps than the night's.
  public var daytimeApps: [UUID: AppChoice]
  public var places: [SavedPlace]
  /// One date for each unlock used this week.
  public var counted: [Date]
  /// The nights before this lock, in any order. Only the newest are kept (`LockNumbers.nightsKept`).
  public var nights: [NightRecord]
  /// It wasn't locking before, so nothing locks until they turn it on.
  public var isPaused: Bool
  /// Nil is until it's turned on.
  public var pausedUntil: Date?

  public init(
    usual: UsualHours?, rules: NightRules = NightRules(), apps: AppChoice,
    daytime: [DaytimeLock] = [], daytimeApps: [UUID: AppChoice] = [:], places: [SavedPlace] = [],
    counted: [Date] = [], nights: [NightRecord] = [], isPaused: Bool = false,
    pausedUntil: Date? = nil
  ) {
    self.usual = usual
    self.rules = rules
    self.apps = apps
    self.daytime = daytime
    self.daytimeApps = daytimeApps
    self.places = places
    self.counted = counted
    self.nights = nights
    self.isPaused = isPaused
    self.pausedUntil = pausedUntil
  }
}

extension LockBook {
  /// It starts at the next lock time. A night that's going on is let go: joining it would lock apps
  /// at a moment nobody chose.
  init(_ start: LockStart, at now: Date, in calendar: Calendar) {
    self.init()
    usual = start.usual
    rules = start.rules
    apps = start.apps
    daytime = start.daytime.map { lock in
      var lock = lock
      lock.on = false
      return lock
    }
    daytimeApps = start.daytimeApps.sorted { $0.key.uuidString < $1.key.uuidString }
      .map { AppsOf(id: $0.key, apps: $0.value) }
    places = start.places
    counted = start.counted
    if start.isPaused { pause = Pause(why: .chosen, from: now, until: start.pausedUntil, at: now) }
    let today = Night(containing: now, in: calendar)
    nights = start.nights.filter { $0.night <= today }.sorted { $0.night < $1.night }
      .suffix(LockNumbers.nightsKept)
    // The nights are counted from when there's something to lock.
    guard isSetUp else { return }
    setUpAt = now
    let goingOn = due(at: now, in: calendar).flatMap { $0.span.lock < now ? $0.night : nil }
    ended = goingOn.map { Ended(night: $0, at: now) }
    // Nights that began before this one are the old lock's to tell.
    let hasBegun = usualSpan(today, in: calendar).map { $0.lock < now } ?? false
    recorded = goingOn ?? (hasBegun ? today : today.adding(-1, in: calendar))
  }
}
