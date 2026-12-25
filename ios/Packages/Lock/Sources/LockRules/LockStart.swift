import Foundation
import Promises

/// What the lock begins with for someone who had the one before it: the same times and apps, and a
/// lock that's on ends when it was going to. The app reads the old files and fills this in.
public struct LockStart: Equatable, Sendable {
  public struct Chosen: Equatable, Sendable {
    public var usual: UsualHours?
    public var rules: NightRules
    public var apps: AppChoice
    public var daytime: [DaytimeLock]
    /// For daytime locks with other apps than the night's.
    public var daytimeApps: [UUID: AppChoice]
    public var places: [SavedPlace]

    public init(
      usual: UsualHours?, rules: NightRules = NightRules(), apps: AppChoice,
      daytime: [DaytimeLock] = [], daytimeApps: [UUID: AppChoice] = [:], places: [SavedPlace] = []
    ) {
      self.usual = usual
      self.rules = rules
      self.apps = apps
      self.daytime = daytime
      self.daytimeApps = daytimeApps
      self.places = places
    }
  }

  public struct On: Equatable, Sendable {
    public var night: Night
    public var span: Span
    public init(night: Night, span: Span) {
      self.night = night
      self.span = span
    }
  }

  public struct DaytimeOn: Equatable, Sendable {
    public var id: UUID
    public var span: Span
    public init(id: UUID, span: Span) {
      self.id = id
      self.span = span
    }
  }

  public struct Between: Equatable, Sendable {
    public var from: Date
    public var until: Date?
    public init(from: Date, until: Date?) {
      self.from = from
      self.until = until
    }
  }

  public struct Seen: Equatable, Sendable {
    public var place: UUID
    public var isInside: Bool
    public var at: Date
    public init(place: UUID, isInside: Bool, at: Date) {
      self.place = place
      self.isInside = isInside
      self.at = at
    }
  }

  public var chosen: Chosen
  /// What was waiting for apps to unlock.
  public var later: Chosen?
  /// Tonight's own times, when they aren't the usual ones.
  public var tonight: On?
  /// The night's lock that's on.
  public var night: On?
  public var daytimeOn: [DaytimeOn] = []
  /// Apps are unlocked for a few minutes, and lock again then.
  public var opened: Between?
  /// When this week's unlocks were used.
  public var counted: [Date] = []
  /// It wasn't locking, so nothing new locks until then. No end is until they turn it on.
  public var paused: Between?
  public var seen: [Seen] = []

  public init(_ chosen: Chosen) { self.chosen = chosen }
}

extension LockBook {
  init(_ start: LockStart, id: UUID, at now: Date, in calendar: Calendar) {
    self.init()
    let chosen = start.chosen
    usual = chosen.usual
    rules = chosen.rules
    apps = chosen.apps
    daytime = chosen.daytime
    daytimeApps = chosen.daytimeApps.sorted { $0.key.uuidString < $1.key.uuidString }
      .map { AppsOf(id: $0.key, apps: $0.value) }
    places = chosen.places
    seen = start.seen.map { PlaceSeen(id: $0.place, isInside: $0.isInside, at: $0.at) }
    setUpAt = now
    turnOffTooMany(keeping: start.daytimeOn.map(\.id))

    if let on = start.night, on.span.unlock > now {
      let lock = min(max(on.span.lock, on.span.unlock - LockNumbers.longest), now)
      let span = Span(lock: lock, unlock: on.span.unlock)
      night = NightOn(night: on.night, span: span, since: span.lock)
      // The old lock began it, and this one can't say how.
      note = NightNote(night: on.night, planned: span, lockedAt: span.lock, start: .cantTell)
    }
    daytimeOn = start.daytimeOn.filter { $0.span.unlock > now }
      .map { DaytimeLockOn(id: $0.id, span: $0.span) }
    if let tonight = start.tonight, night == nil, start.paused == nil {
      self.tonight = Tonight(night: tonight.night, span: tonight.span, why: .planned, at: now)
    }
    // Nights before this one are the old lock's to tell.
    let first = night?.night ?? Night(containing: now, in: calendar)
    recorded = first.adding(-1, in: calendar)
    if let later = start.later, isAnythingOn { wait(for: later, not: chosen) }
    if let paused = start.paused {
      let from = lastUnlock ?? min(paused.from, now)
      pause = Pause(why: .chosen, from: from, until: paused.until, at: now)
    }
    goOn(start, id, at: now)
  }

  /// An unlock under way goes on and locks again when it said.
  private mutating func goOn(_ start: LockStart, _ id: UUID, at now: Date) {
    counted = start.counted
    guard let opened = start.opened, let until = opened.until, until > now, night != nil,
      daytimeOn.isEmpty
    else { return }
    let isCounted = !counted.isEmpty
    // The same date in both, so "Lock again" gives this one back.
    if isCounted { counted[0] = opened.from }
    unlock = Unlock(
      id: id, kind: .fiveMinutes, opens: opened.from, locksAgain: until, isOpen: true,
      isCounted: isCounted)
  }

  private mutating func wait(for chosen: LockStart.Chosen, not old: LockStart.Chosen) {
    if let usual = chosen.usual, usual != self.usual { later.append(.setUsual(usual)) }
    if chosen.rules != rules { later.append(.setRules(chosen.rules)) }
    if chosen.apps != apps { laterApps.append(AppsOf(id: nil, apps: chosen.apps)) }
    for place in chosen.places where !places.contains(place) { later.append(.savePlace(place)) }
    for old in daytime where !chosen.daytime.contains(where: { $0.id == old.id }) {
      later.append(.deleteDaytime(old.id))
    }
    for var new in chosen.daytime where !old.daytime.contains(new) {
      if isWrong(.saveDaytime(new)) != nil { new.on = false }
      later.append(.saveDaytime(new))
    }
    for (id, apps) in chosen.daytimeApps.sorted(by: { $0.key.uuidString < $1.key.uuidString })
    where ownApps(of: id) != apps {
      laterApps.append(AppsOf(id: id, apps: apps))
    }
  }

  /// The old lock took 8 kinds of hours, and there's room for 3 beside the night. The rest are kept,
  /// turned off.
  private mutating func turnOffTooMany(keeping on: [UUID]) {
    let first = daytime.indices.sorted { a, b in
      on.contains(daytime[a].id) && !on.contains(daytime[b].id)
        || on.contains(daytime[a].id) == on.contains(daytime[b].id) && a < b
    }
    var hours: Set<DaytimeLock.Hours> = []
    for index in first where daytime[index].on {
      if hours.contains(daytime[index].hours) || hours.count < LockNumbers.daytimePatterns {
        hours.insert(daytime[index].hours)
      } else {
        daytime[index].on = false
      }
    }
  }
}
