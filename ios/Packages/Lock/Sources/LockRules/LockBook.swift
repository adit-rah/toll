import Foundation
import Promises

/// Everything the lock keeps between wakes, in one file. Features never write it: they send commands,
/// and one function works out from this and the time whether apps are locked, until when, and what to
/// wake for next.
public struct LockBook: Codable, Equatable, Sendable {
  /// What someone chose, until they choose something else.
  package var usual: UsualHours?
  package var rules = NightRules()
  var apps = AppChoice()
  package var daytime: [DaytimeLock] = []
  /// A daytime lock without its own here locks the night's.
  var daytimeApps: [AppsOf] = []
  package var places: [SavedPlace] = []

  /// What's different about one night. There is only one, so the last choice wins.
  var tonight: Tonight?
  var pause: Pause?
  var unlock: Unlock?
  var skippedToday: [SkippedToday] = []

  /// The locks that are on, each with the end it was given. Nothing moves that end later.
  var night: NightOn?
  var daytimeOn: [DaytimeLockOn] = []
  /// Changes made while something was locked. They start when nothing is.
  var later: [LockCommand] = []
  var laterApps: [AppsOf] = []

  /// When unlocks that count began, for this week's number.
  var counted: [Date] = []
  /// The same for daytime locks. Theirs don't use up the night's.
  var countedByDay: [Date] = []
  /// The last night that ended, and when. Both, because a flight can bring the same evening twice.
  var ended: Ended?
  var setUpAt: Date?
  /// The last moment apps were meant to stay open: a pause that ended, or coming home. A lock isn't
  /// late before this.
  var freeUntil: Date?
  /// When the last pause ran out. A daytime lock that began during it stays off.
  var pauseEnded: Date?

  var access = Access.notAsked
  var appsReadable = true
  /// Daytime locks whose own apps iPhone no longer knows.
  var daytimeAppsGone: Set<UUID> = []
  /// Screen Time access was taken away. iPhone then forgets what every choice stood for, and says
  /// nothing about it when access is back, so those apps have to be chosen again.
  var appsVoid = false
  var daytimeAppsVoid: Set<UUID> = []
  var seen: [PlaceSeen] = []
  var clock: ClockAnchor?
  /// The time zone it last looked in.
  var zone: String?

  var note: NightNote?
  /// The newest nights. Older ones are kept elsewhere, so this file stays small.
  package var nights: [NightRecord] = []
  var recorded: Night?
  var timers = TimerBook()
  var faults: [LockFault] = []
  /// The phone this was written on. A backup can bring it to another one.
  var phone: String?

  public init() {}

  var isAnythingOn: Bool { locksOn > 0 }
  /// Something is on, and they're where it locks.
  var isHolding: Bool { night?.isAway == false || daytimeOn.contains { !$0.isAway } }
  var locksOn: Int { (night == nil ? 0 : 1) + daytimeOn.count }
  /// iPhone lets it lock, and there's something to lock.
  var canLock: Bool { access == .allowed && apps.isChosen && appsReadable && !appsVoid }
  func canLock(_ id: UUID) -> Bool {
    guard let own = ownApps(of: id) else { return canLock }
    return access == .allowed && own.isChosen && !daytimeAppsGone.contains(id)
      && !daytimeAppsVoid.contains(id)
  }
  func ownApps(of id: UUID) -> AppChoice? { daytimeApps.first { $0.id == id }?.apps }
  var home: SavedPlace? { places.first(where: \.isHome) }

  /// What to do to the chosen apps.
  public var shield: Shield {
    let days = daytimeOn.filter { !$0.isAway }
    guard unlock?.isOpen != true, isHolding else { return .open }
    // Something is locked and this can't say what: whatever iPhone holds shut stays shut.
    let isKnown = (night?.isAway != false || canLock) && days.allSatisfy { canLock($0.id) }
    return isKnown ? .shut : .leave
  }

  /// The apps of every lock that holds now, each with the ones it keeps open. An app in two of them
  /// stays shut until both end.
  var shut: [AppChoice] {
    guard shield == .shut else { return [] }
    var all = night?.isAway == false ? [apps] : []
    for on in daytimeOn where !on.isAway {
      let apps = ownApps(of: on.id) ?? apps
      if !all.contains(apps) { all.append(apps) }
    }
    return all
  }

  /// What was chosen, for whoever can ask iPhone about it.
  public var nightChoice: AppChoice { apps }
  public var daytimeChoices: [(id: UUID, apps: AppChoice)] {
    daytimeApps.compactMap { one in one.id.map { ($0, one.apps) } }
  }

  /// iPhone's last answer about Screen Time access.
  package var lastAccess: Access { access }

  /// Whether a program looked at this one last.
  package func isLater(than other: LockBook) -> Bool {
    (clock?.at ?? .distantPast) >= (other.clock?.at ?? .distantPast)
  }

  /// What kept the lock from doing its work, newest last.
  public var troubles: [LockFault] { faults }
  /// The names of the timers iPhone took.
  public var timerNames: [String] { timers.running.map(\.timer.name) }

  /// Apps are open for a while, and nothing is set to lock them again. Whoever shows it has to say so:
  /// they lock when the phone next asks.
  public var hasNoTimerToLock: Bool { unlock.map { $0.isOpen && $0.hasNoTimer } ?? false }

  public enum Shield: String, Codable, Sendable { case shut, open, leave }

  /// The end of the last lock that's on.
  var lastUnlock: Date? {
    ([night?.span.unlock] + daytimeOn.map(\.span.unlock)).compactMap { $0 }.max()
  }

  mutating func note(_ fault: LockFault.Kind, at now: Date, _ detail: String = "") {
    // The same fault at every wake would push out everything else.
    if let last = faults.last(where: { $0.kind == fault && $0.detail == detail }),
      now.timeIntervalSince(last.at) < 3600, now >= last.at
    {
      return
    }
    faults.append(LockFault(kind: fault, at: now, detail: detail))
    faults = faults.suffix(LockNumbers.faultsKept)
  }
}

/// The chosen apps, as iPhone gave them. Only the code that talks to iPhone can open `data`.
public struct AppChoice: Codable, Equatable, Sendable {
  public var data: Data?
  public var count: Int
  /// Apps that stay open inside a chosen category.
  public var keptOpen: Data?

  public init(data: Data? = nil, count: Int = 0, keptOpen: Data? = nil) {
    self.data = data
    self.count = count
    self.keptOpen = keptOpen
  }

  var isChosen: Bool { data != nil && count > 0 }
}

/// One lock's apps. No id is the night.
struct AppsOf: Codable, Equatable, Sendable {
  var id: UUID?
  var apps: AppChoice
}

struct Ended: Codable, Equatable, Sendable {
  var night: Night
  var at: Date
}

/// Screen Time access. An answer nobody knows is `off`: never a lock that might not be there.
public enum Access: String, Codable, Sendable { case notAsked, allowed, off }

struct Tonight: Codable, Equatable, Sendable {
  var night: Night
  /// When to lock and unlock. On a skipped night, the lock that was skipped.
  var span: Span
  var why: Changed
  var from: Doorway?
  /// When it was chosen. Against a pause, the later choice wins.
  var at: Date
  /// What it replaced, for Undo.
  var before: Before?
  var undoUntil: Date?

  struct Before: Codable, Equatable, Sendable {
    var span: Span
    var why: Changed
    var at: Date
  }

  var isSkipped: Bool { why == .skipped }
}

struct Pause: Codable, Equatable, Sendable {
  var why: PauseReason
  var from: Date
  /// Nil is until it's turned back on.
  var until: Date?
  /// When it was chosen.
  var at: Date

  func covers(_ now: Date) -> Bool { from <= now && until.map { now < $0 } ?? true }
}

struct Unlock: Codable, Equatable, Sendable {
  var id: UUID
  var kind: UnlockKind
  var opens: Date
  var locksAgain: Date
  /// A program really unlocked the apps. Until then they're still shut, whatever the time.
  var isOpen = false
  var isCounted = false
  /// iPhone refused the timer that locks again. "It's urgent" opens all the same, and any look at the
  /// lock after its time locks.
  var hasNoTimer = false
  /// This ends a lock that was started early, and nothing locks again before the usual time.
  var endsEarlyLock = false
}

struct SkippedToday: Codable, Equatable, Sendable {
  var id: UUID
  var until: Date
}

struct NightOn: Codable, Equatable, Sendable {
  var night: Night
  var span: Span
  var since: Date
  /// What locked it, when a tap did.
  var from: Doorway?
  var early = false
  var undoUntil: Date?
  /// "Only at home" is on, and they left. Coming back locks again.
  var isAway = false
}

struct DaytimeLockOn: Codable, Equatable, Sendable {
  var id: UUID
  var span: Span
  var isAway = false
}

struct PlaceSeen: Codable, Equatable, Sendable {
  var id: UUID
  var isInside: Bool
  var at: Date
}

/// Something that kept the lock from doing its work. Kept, so it can be told and found again.
public struct LockFault: Codable, Equatable, Sendable {
  public enum Kind: String, Codable, Sendable {
    case accessOff, appsUnreadable, timerRefused, wakeMissed, wakeCutOff, fileLost, clockMoved
  }
  public var kind: Kind
  public var at: Date
  public var detail: String

  public init(kind: Kind, at: Date, detail: String = "") {
    self.kind = kind
    self.at = at
    self.detail = detail
  }
}
