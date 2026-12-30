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
  var deletedApps: DeletedApps?
  package var places: [SavedPlace] = []

  /// What's different about one night. There is only one, so the last choice wins.
  var tonight: Tonight?
  var pause: Pause?
  var unlock: Unlock?
  var skippedToday: [SkippedToday] = []

  /// The locks that are on, each with the end it was given. That only moves when the clock does.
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
  var past = Past()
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
  /// What the clock said at each moment that was chosen by the clock.
  var said: [ClockSaid] = []

  var note: NightNote?
  /// The newest nights. Older ones are kept elsewhere, so this file stays small.
  package var nights: [NightRecord] = []
  var recorded: Night?
  var timers = TimerBook()
  /// Ends of the ways out that a look has already taken in, so none opens apps twice.
  var wayOuts: [Date] = []
  var faults: [LockFault] = []
  /// Since when each file that couldn't be read has been kept. The file itself can't say: one that can't
  /// be opened keeps the date it had.
  var asides: [Int: Date] = [:]
  /// The phone this was written on. A backup can bring it to another one.
  var phone: String?

  public init() {}

  var isAnythingOn: Bool { locksOn > 0 }
  /// Something is on that locks apps here and now.
  var isHolding: Bool { !holding.isEmpty }
  var locksOn: Int { (night == nil ? 0 : 1) + daytimeOn.count }
  /// iPhone lets it lock, and there's something to lock.
  var canLock: Bool { access == .allowed && apps.isChosen && appsReadable && !appsVoid }
  func canLock(_ id: UUID) -> Bool {
    if daytimeAppsVoid.contains(id) { return false }
    guard let own = ownApps(of: id) else { return canLock }
    return access == .allowed && own.isChosen && !daytimeAppsGone.contains(id)
  }
  func ownApps(of id: UUID) -> AppChoice? { daytimeApps.first { $0.id == id }?.apps }
  var home: SavedPlace? { places.first(where: \.isHome) }

  /// The apps of every lock that's on where they are, each with the ones it keeps open. An app in two
  /// of them stays shut until both end. A lock whose apps iPhone no longer knows holds nothing.
  private var holding: [AppChoice] {
    var all = night?.isAway == false && canLock ? [apps] : []
    for on in daytimeOn where !on.isAway && canLock(on.id) {
      let apps = ownApps(of: on.id) ?? apps
      if !all.contains(apps) { all.append(apps) }
    }
    return all
  }
  /// What iPhone should hold shut now.
  public var shut: [AppChoice] { unlock?.isOpen == true ? [] : holding }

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

  /// This is a newer version's. It may have been here since, and then its own is the later one.
  package func with(_ mine: LockBook?) -> LockBook {
    mine.flatMap { isLater(than: $0) ? nil : $0.choosing(as: self) } ?? self
  }

  /// What kept the lock from doing its work, newest last.
  public var troubles: [LockFault] { faults }
  /// The names of the timers iPhone took.
  public var timerNames: [String] { timers.running.map(\.timer.name) }

  /// The apps have to be chosen again: they were lost, or iPhone no longer knows them. While apps are
  /// locked the status says that, so whoever shows it asks this too.
  public var needsApps: Bool {
    access != .off
      && (appsVoid || apps.data != nil && !(appsReadable && apps.isChosen))
  }

  /// The end of the last lock that's on.
  var lastUnlock: Date? {
    ([night?.span.unlock] + daytimeOn.map(\.span.unlock)).compactMap { $0 }.max()
  }

  mutating func note(_ fault: LockFault.Kind, at now: Date, _ detail: String = "") {
    // The same fault at every wake would push out everything else.
    let lasts = fault == .wakeCutOff ? LockNumbers.lookingLasts : 3600
    if let last = faults.last(where: { $0.kind == fault && $0.detail == detail }),
      now.timeIntervalSince(last.at) < lasts, now >= last.at
    {
      return
    }
    faults.append(LockFault(kind: fault, at: now, detail: detail))
    faults = faults.suffix(LockNumbers.faultsKept)
  }
}

extension AppChoice {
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
  /// Nobody skipped it: these hours, chosen for that night, were over before it.
  var hoursOver: Span? = nil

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
  /// There were no times yet when it was chosen: turning the lock on is what sets it up.
  var isSettingUp: Bool? = nil

  func covers(_ now: Date) -> Bool { from <= now && until.map { now < $0 } ?? true }
}

struct Unlock: Codable, Equatable, Sendable {
  var id: UUID
  var kind: UnlockKind
  /// The distant past when nothing may be told about it later.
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
  /// Which locked app it was asked for from, as a mark.
  var from: String? = nil
  /// Only its end is kept, never when it began.
  var isForHelp: Bool { opens == .distantPast }
  /// Then not even a fault may say that there was one.
  func hides(_ timer: String) -> Bool { isForHelp && timer.contains(name) }
}

struct SkippedToday: Codable, Equatable, Sendable {
  var id: UUID
  var until: Date
  /// Someone skipped it. Otherwise it ended, or was let go.
  var isAsked: Bool? = nil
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
  /// How far the clock was ahead as it began (`ClockAnchor.ahead`).
  var ahead: TimeInterval? = nil
}

struct DaytimeLockOn: Codable, Equatable, Sendable {
  var id: UUID
  var span: Span
  var isAway = false
  /// The same as the night's.
  var ahead: TimeInterval? = nil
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
