import Foundation
import Promises

/// Why a program is looking at the lock now. It never says what to do: every wake only means "look at
/// the clock".
public enum LockWake: Codable, Equatable, Sendable {
  /// The app was opened, or is on screen.
  case app
  /// A button on a locked app, in a widget or anywhere else outside the app.
  case tap
  /// iPhone says they came to a place or left one.
  case place
  /// One of the lock's own timers. `isStart` is its first look: iPhone gives it when the phone is
  /// first used inside the timer's hours.
  case timer(String, isStart: Bool)

  var isTimer: Bool { if case .timer = self { true } else { false } }
  /// A timer that locks nothing itself: the ones after an unlock time, and midday's.
  var isAfterLocks: Bool {
    guard case .timer(let name, _) = self else { return false }
    return ["check.", "daycheck.", "end.", LockBook.middayName].contains { name.hasPrefix($0) }
  }
  var isStart: Bool { if case .timer(_, isStart: true) = self { true } else { false } }
}

/// What's true on the phone at a wake, asked fresh each time.
public struct LockReading: Equatable, Sendable {
  public var access: Access
  /// Whether the chosen apps still stand for something iPhone can lock.
  public var appsReadable: Bool
  /// The daytime locks whose own apps no longer do.
  public var daytimeAppsGone: Set<UUID>
  /// The app itself was told that access is gone, so iPhone forgets what every choice stood for.
  public var choicesAreVoid: Bool
  /// The places it can say something about now.
  public var places: [UUID: Bool]
  public var ticks: Ticks?
  public var phone: String?
  /// Nil when it wasn't a button on a locked app that woke the lock.
  public var tapped: Tapped?

  public init(
    access: Access, appsReadable: Bool = true, daytimeAppsGone: Set<UUID> = [],
    choicesAreVoid: Bool = false,
    places: [UUID: Bool] = [:], ticks: Ticks? = nil,
    phone: String? = nil, tapped: Tapped? = nil
  ) {
    self.access = access
    self.appsReadable = appsReadable
    self.daytimeAppsGone = daytimeAppsGone
    self.choicesAreVoid = choicesAreVoid
    self.places = places
    self.ticks = ticks
    self.phone = phone
    self.tapped = tapped
  }
}

/// Which locked app or site someone wants more time in, as a mark that only tells one from another. Nil
/// when it could be any of several, or when they only closed it.
public struct Tapped: Equatable, Sendable {
  public var mark: String?
  public init(mark: String?) { self.mark = mark }
}

/// Seconds nobody can change by setting the clock. They start again when the phone does.
public struct Ticks: Codable, Equatable, Sendable {
  /// Which start of the phone they count from. Nil when iPhone doesn't say.
  public var boot: String?
  public var seconds: Double

  public init(boot: String?, seconds: Double) {
    self.boot = boot
    self.seconds = seconds
  }
}

struct ClockAnchor: Codable, Equatable, Sendable {
  var at: Date
  var ticks: Ticks?
  /// How far someone has set the clock ahead of what it was, all in all. Below zero it's behind.
  var ahead: TimeInterval? = nil

  enum Moved: Equatable {
    case by(TimeInterval)
    /// It went back, and a restart hides how far.
    case unknown
  }

  func ahead(after moved: Moved?) -> TimeInterval? {
    switch moved {
    case .by(let seconds): (ahead ?? 0) + seconds
    case .unknown: nil
    case nil: ahead
    }
  }
  func moved(at now: Date, _ ticks: Ticks?) -> Moved? {
    let passed = now.timeIntervalSince(at)
    if let ticks, let was = self.ticks {
      let by = passed - (ticks.seconds - was.seconds)
      if let boot = ticks.boot, boot == was.boot {
        return abs(by) > LockNumbers.clockMoved ? .by(by) : nil
      }
      // Nobody says whether the phone was restarted. If it had been, more time would have passed than
      // it has been on since. Less has, so it wasn't, and the clock was set forward.
      if ticks.boot == nil || was.boot == nil, ticks.seconds >= was.seconds, passed >= 0,
        passed < ticks.seconds, by > LockNumbers.clockMoved
      {
        return .by(by)
      }
    }
    return now < at - LockNumbers.clockMoved ? .unknown : nil
  }
}

extension LockBook {
  /// `asked` is when somebody looked where they are.
  mutating func take(
    _ reading: LockReading, at now: Date, asked: Date, in calendar: Calendar
  ) {
    if let was = phone, let phone = reading.phone, was != phone { forgetTheOldPhone() }
    phone = reading.phone ?? phone
    if access != .off, reading.access == .off, isSetUp { note(.accessOff, at: now) }
    if appsReadable, !reading.appsReadable, apps.data != nil { note(.appsUnreadable, at: now) }
    for id in reading.daytimeAppsGone.subtracting(daytimeAppsGone) {
      note(.appsUnreadable, at: now, id.uuidString)
    }
    access = reading.access
    appsReadable = reading.appsReadable
    daytimeAppsGone = reading.daytimeAppsGone
    if reading.choicesAreVoid {
      appsVoid = appsVoid || apps.data != nil
      // One that was deleted too: brought back, it doesn't lock the night's apps instead.
      daytimeAppsVoid.formUnion(daytimeApps.compactMap(\.id) + [deletedApps?.id].compactMap { $0 })
      deletedApps = nil
    }
    for (id, isInside) in reading.places {
      if let last = seen.last(where: { $0.id == id }), last.at > asked, last.at <= now { continue }
      seen.removeAll { $0.id == id }
      seen.append(PlaceSeen(id: id, isInside: isInside, at: asked))
    }
    seen.removeAll { place in !places.contains { $0.id == place.id } }
    if let ended { past.ended = Past.adding(ended, to: past.ended) }
    let wentBack = clock.map { $0.at.timeIntervalSince(now) } ?? 0
    let moved = clock?.moved(at: now, reading.ticks)
    clock = ClockAnchor(at: now, ticks: reading.ticks, ahead: clock?.ahead(after: moved))
    switch moved {
    case .by(let seconds):
      shift(by: seconds, at: now)
      if seconds < 0 { endWhatOnlyTheWrongClockBegan(at: now, in: calendar) }
    case .unknown: openForGood(at: now)
    case nil: break
    }
    if wentBack > 0 { clockWentBack(by: wentBack, at: now, in: calendar) }
    if let tapped = reading.tapped, night != nil {
      note?.asked = tapped.mark.map { NightNote.Asked(mark: $0, at: now) }
    }
  }

  /// A lock that's on ends after the same time as before, whatever the clock now says.
  private mutating func shift(by seconds: TimeInterval, at now: Date) {
    if unlock?.isForHelp == false { unlock?.opens += seconds }
    unlock?.locksAgain += seconds
    guard isAnythingOn else { return }
    note(.clockMoved, at: now, "\(Int(seconds))")
    if var on = night {
      on.span = on.span.moved(by: seconds)
      on.since += seconds
      on.undoUntil = on.undoUntil.map { $0 + seconds }
      if let tonight, tonight.night == on.night {
        self.tonight?.span = tonight.span.moved(by: seconds)
        if tonight.why == .byHand { self.tonight?.at += seconds }
      }
      note?.shift(by: seconds)
      night = on
    }
    for index in daytimeOn.indices {
      daytimeOn[index].span = daytimeOn[index].span.moved(by: seconds)
    }
  }

  /// Nobody can tell how much of these locks is left, and none may run longer than it said.
  private mutating func openForGood(at now: Date) {
    guard isAnythingOn else {
      unlock = nil
      return
    }
    note(.clockMoved, at: now)
    if let on = night { ended = Ended(night: on.night, at: now) }
    for on in daytimeOn { skippedToday.append(SkippedToday(id: on.id, until: now)) }
    night = nil
    daytimeOn = []
    unlock = nil
  }

  /// A lock that ran on another phone says nothing about this one, and neither do its apps.
  private mutating func forgetTheOldPhone() {
    night = nil
    daytimeOn = []
    unlock = nil
    tonight = nil
    past = Past()
    note = nil
    apps = AppChoice()
    daytimeApps = []
    deletedApps = nil
    daytimeAppsGone = []
    (appsVoid, daytimeAppsVoid) = (false, [])
    laterApps = []
    timers = TimerBook()
    clock = nil
  }
}

extension Span {
  /// Whether enough is left to lock for. The shortest lock has only just enough, and iPhone's call for
  /// its start can come a moment late.
  func isWorthIt(at now: Date) -> Bool {
    let isOnTime = now >= lock && now.timeIntervalSince(lock) <= LockNumbers.onTime
    return (isOnTime ? seconds : unlock.timeIntervalSince(now)) >= LockNumbers.shortest
  }

  func moved(by seconds: TimeInterval) -> Span {
    Span(lock: lock + seconds, unlock: unlock + seconds)
  }
  /// No lock is longer than the longest, whatever asked for it.
  var capped: Span {
    Span(lock: lock, unlock: min(unlock, lock + LockNumbers.longest))
  }
  var seconds: TimeInterval { unlock.timeIntervalSince(lock) }
}
