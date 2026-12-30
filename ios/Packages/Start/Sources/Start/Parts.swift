import EarlierFiles
import Foundation
import Promises
import SavedFiles

/// A part of the app that can be off after it opens.
public enum AppPart: String, CaseIterable, Sendable {
  /// The folder that stays out of backups couldn't be made, so nothing about health is kept.
  case folders
  /// Deleting everything isn't over.
  case deletion
  /// What the earlier version had set up hasn't all come over.
  case handOver
  case lock, plan, messages, friends
  /// For pages: windows and the shop, the evening's tasks and timers, iPhone's other questions, and
  /// the sky where they are.
  case windows, evening, questions, sky
}

/// What a lock that has nothing yet begins with.
public enum Beginning: Sendable, Equatable {
  /// What the earlier version had set up.
  case earlier(HandOver)
  /// The times and rules from a backup of this version's. It has no apps.
  case backup(SettingsCopy)
  case nothing
}

/// What the lock is to begin with, whatever it's begun from. The app's root only copies it across.
public struct LockSeed: Sendable, Equatable {
  public var usual: UsualHours?
  public var rules = NightRules()
  public var apps = AppChoice()
  public var daytime: [DaytimeLock] = []
  public var daytimeApps: [UUID: AppChoice] = [:]
  public var places: [SavedPlace] = []
  public var counted: [Date] = []
  public var nights: [NightRecord]
  public var isPaused = false
  /// Nil is until it's turned on.
  public var pausedUntil: Date?

  /// `count` reads how many apps a choice holds, which only iPhone can.
  public init(_ start: Beginning, nights: [NightRecord], count: (Data?) -> Int?) {
    self.nights = nights
    func choice(_ kept: EarlierApp.Apps) -> AppChoice {
      AppChoice(
        data: kept.data, count: kept.count ?? count(kept.data) ?? 0, keptOpen: kept.keptOpen)
    }
    switch start {
    case .earlier(let old):
      usual = old.chosen.usual
      rules = old.chosen.rules
      apps = choice(old.chosen.apps)
      daytime = old.chosen.daytime
      daytimeApps = old.chosen.daytimeApps.mapValues(choice)
      places = old.chosen.places
      counted = old.counted
      isPaused = old.paused != nil
      pausedUntil = old.paused?.until
    case .backup(let copy):
      // A backup has no apps: they're chosen again on a new iPhone.
      usual = copy.usual
      rules = copy.rules
      daytime = copy.daytime
    case .nothing:
      break
    }
  }
}

/// The lock on this iPhone, brought by whoever may load it.
public struct AppLock: Sendable {
  /// `phone` is this iPhone's own mark.
  public let make: @Sendable (_ phone: String?) -> any StartingLock
  /// Every shield of the lock's off, with no file and no timer.
  public let openAll: @Sendable () -> Void
  /// The same, and then the timer that locks them again, still with no file. When that is, or nil when
  /// iPhone refused it.
  private let wayOut: @Sendable (_ way: LockCommand, _ now: Date, _ calendar: Calendar) -> Date?
  /// Whether the second line of a locked app's menu is what opened the app. True once for each tap.
  let takeLine: @Sendable (_ now: Date) -> Bool

  public init(
    make: @escaping @Sendable (_ phone: String?) -> any StartingLock,
    openAll: @escaping @Sendable () -> Void,
    wayOut: @escaping @Sendable (_ way: LockCommand, _ now: Date, _ calendar: Calendar) -> Date?,
    takeLine: @escaping @Sendable (_ now: Date) -> Bool = { _ in false }
  ) {
    self.make = make
    self.openAll = openAll
    self.wayOut = wayOut
    self.takeLine = takeLine
  }

  public func isFromLockedMenu(at now: Date) async -> Bool {
    await Task.detached(executorPreference: OwnThread("menu on a locked app")) { [takeLine] in
      takeLine(now)
    }.value
  }

  public func openAnyway(_ way: LockCommand, at now: Date, in calendar: Calendar) async -> Date? {
    await withCheckedContinuation { (waiting: CheckedContinuation<Date?, Never>) in
      // On a thread of its own. It may wait a few seconds for iPhone, and the threads that everything
      // else runs on may all be stuck on the file that kept the lock out.
      let thread = Thread { [wayOut] in waiting.resume(returning: wayOut(way, now, calendar)) }
      thread.qualityOfService = .userInitiated
      thread.start()
    }
  }

  /// The lock's step of "Delete everything". No mark: nothing is to be written on the way out.
  public func forget(at now: Date) async {
    await forgetting(make(nil), at: now)
  }
}

/// The lock, as starting it needs it.
public protocol StartingLock: LockPart {
  /// There was a lock before this one, and this one has nothing yet.
  var isFirstTime: Bool { get }
  /// Saves what it begins with in one go. The earlier nights may come with any of them.
  func begin(with start: Beginning, nights: [NightRecord], at now: Date) async
  func look(at now: Date) async
  /// Its book, to work out in memory what it would do. Nil when only the lock itself can say.
  func inMind() -> (any LockInMind)?
  /// Told when what it last said isn't so any more: a timer was refused after the answer, or the phone was
  /// asked behind a page and knew better.
  func whenChanged(_ hears: @escaping @Sendable () -> Void)
}

extension StartingLock {
  public func inMind() -> (any LockInMind)? { nil }
}

public enum LockSeat: Sendable {
  case real(any StartingLock)
  /// Locks nothing. What the earlier version left is then left alone too.
  case standIn(any LockPart)

  var isReal: Bool {
    if case .real = self { true } else { false }
  }

  var part: any LockPart {
    switch self {
    case .real(let lock): lock
    case .standIn(let lock): lock
    }
  }
}

public struct MessageParts: Sendable {
  public let messages: any MessagePart
  public let outbox: any Outbox

  public init(messages: any MessagePart, outbox: any Outbox) {
    self.messages = messages
    self.outbox = outbox
  }
}

public struct FriendParts: Sendable {
  public let friends: any FriendsPart
  public let letters: any LettersPart
  public let post: any PostPart

  public init(friends: any FriendsPart, letters: any LettersPart, post: any PostPart) {
    self.friends = friends
    self.letters = letters
    self.post = post
  }
}

/// What "Delete everything" says to the lock: its own command, which opens every app and deletes its
/// files and timers. It never goes through the door.
public func forgetting(_ lock: any LockPart, at now: Date) async {
  _ = await lock.send(.deleteEverything, at: now)
}

/// What the screens are given. A part that's nil is off.
public struct Started: Sendable {
  public internal(set) var lock: (any LockPart)?
  public internal(set) var plan: (any PlanPart)?
  public internal(set) var messages: MessageParts?
  public internal(set) var friends: FriendParts?
  public internal(set) var off: Set<AppPart> = []
  /// What an earlier version saved couldn't be read, and nobody has been told yet.
  public internal(set) var lostSomething = false
  /// Parts that haven't answered yet. They're not off and there isn't "none" of anything in them:
  /// nobody knows yet. `Starter.rest` gives them when they're in.
  public internal(set) var reading: Set<AppPart> = []
  /// False while deleting could still erase whatever is set up next, and unless there's no plan yet,
  /// so that nothing is set up over one.
  public internal(set) var maySetUp = true
  /// How "Delete everything" ended, when there's something to tell.
  public internal(set) var deletion: Deletion?
  /// It couldn't even be written down, which means the iPhone is full. Everything is still there.
  public var couldNotDelete: Bool { deletion == .notBegun }

  /// What's still on the phone after "Delete everything", to be told.
  public internal(set) var stays: [Saved] = []

  public func planState(at now: Date) -> PlanState {
    if reading.contains(.plan) { return .reading }
    // No part to ask is not the same as no plan.
    guard let plan, plan.canRead() else { return .unreadable }
    return plan.plan(at: now).map(PlanState.here) ?? .notMade
  }
}

/// What's wrong with the app itself, for the pages. Every answer is from memory, so a snapshot never
/// waits for it.
public protocol TroublePart: Sendable {
  /// What a report would say. Nil when nothing is wrong.
  func snag() -> Snag?
  /// What's worth a card now.
  func toTell(at now: Date, in calendar: Calendar, isNight: Bool) -> Snag.What?
  /// They've read the card.
  func heard(at now: Date) async
  /// Looks again at what can only be read slowly. At every return to the front.
  func look() async
}

/// How long a start waits before it goes on without a part.
public struct StartWaits: Sendable {
  let part: Duration
  let lock: Duration

  public init(part: Duration, lock: Duration) { (self.part, self.lock) = (part, lock) }

  public static var app: StartWaits { StartWaits(part: partPatience, lock: lockPatience) }
}

extension StartingPhone {
  public var startWaits: StartWaits { .app }
}

extension StartingPhone {
  /// Does it, and says how long it took.
  func timed<T>(
    _ what: StaticString, isolation: isolated (any Actor)? = #isolation, _ work: () async -> T
  ) async -> T {
    let began = ContinuousClock.now
    let done = await work()
    took(what, began.duration(to: .now))
    return done
  }
}

/// The phone, as starting needs it. A nil answer is a part that couldn't be started. Nothing here
/// waits on the network.
public protocol StartingPhone: Sendable {
  /// The app's own, except on a test's phone with nothing on it that can be late. There every answer
  /// is waited for, so that nothing turns on how busy the computer is.
  var startWaits: StartWaits { get }
  /// `Folders.prepare`.
  func prepareFolders() async -> Bool
  /// `DeleteEverything.goOn`.
  func finishDeletion(at now: Date) async -> EraseResult?
  func lock() async -> LockSeat?
  /// How long one of the lock's steps at an opening took, for the diary.
  func took(_ what: StaticString, _ time: Duration)
  /// Takes every shield off, at once: no file, no timer, nothing to wait for, and nothing locks
  /// again. For while everything is being deleted, and the only unlock that does without a timer.
  func openEverything() async
  /// The way out when there's no lock to ask. It opens every app first, and then asks iPhone for the
  /// timer that locks them again. When that is, or nil when iPhone refused it.
  func openAnyway(_ way: LockCommand, at now: Date, in calendar: Calendar) async -> Date?
  /// Whether the app was opened from the menu on a locked app, to go on from there. True only once.
  func isFromLockedMenu(at now: Date) async -> Bool
  /// `DeleteEverything.start`. Someone asked for it, and said yes.
  func deleteEverything(at now: Date) async -> EraseResult?
  /// How it ended has been read.
  func deletionRead(at now: Date) async
  /// Someone asked to try again: files that had stopped the app are read once more.
  func readAgain() async
  /// The parts handed out until now write nothing from here on.
  func letGo() async
  /// The times and rules a new iPhone starts with, from its backup.
  func settings() async -> SettingsCopy?
  /// "Just the lock" goes to a new iPhone with the settings.
  func keepJustTheLock(_ on: Bool) async
  func keepSettings(of lock: any LockPart) async
  /// Adds the lock's nights, and the earlier version's until they're in, to the file of all nights.
  /// Asked only with the real lock, and only while the folder that stays out of backups is there.
  func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async
  /// That what the earlier version had set up couldn't be read, and nobody has seen that said yet.
  func isLost() async -> Bool
  /// Tries again to save what the parts handed out couldn't.
  func saveWhatWaits() async
  func setLost(_ isLost: Bool) async
  /// Nil when they can't be read now.
  func readEarlierNights(in calendar: Calendar) async -> [NightRecord]?
  /// With the apps already forgotten when they were chosen on another iPhone.
  func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found
  /// The places it watched. Nothing of the new lock's is watched yet when this is asked.
  func stopEarlierPlaces() async
  /// Its reminders and background task. Its shields and timers are the lock's to lift, at its first
  /// wake, which may be before the app has ever been opened.
  func clearEarlier() async
  /// `keeps` is false while the lock stands in. Its times are ones nobody chose, so then the plan and
  /// the messages save nothing and send nothing.
  func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)?
  func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts?
  func friends() async -> FriendParts?
  /// Where what's asked of the lock is written down until it's done.
  var asked: (any Storing<LockAsked>)? { get }
  /// Where what iPhone last said is kept.
  var said: (any Storing<PhoneSaid>)? { get }
  /// The version of the app that someone opened last, before this run and as of now. Nil when it isn't
  /// known.
  var openedBefore: String? { get }
  var openedLast: String? { get }
  /// The files the parts have opened, read once, so that a page needn't. It may take as long as the disk.
  func readFilesAhead()
  /// Comes back once every file is as whoever changed it left it.
  func settled() async
  /// While they're held, setup's and the plan's files are kept in mind and not written.
  func holdAnswers()
  func letAnswersGo()
  /// Told each time something that was answered couldn't be saved.
  func whenUnsaved(_ hear: @escaping @Sendable () -> Void)
}

extension StartingPhone {
  public var asked: (any Storing<LockAsked>)? { nil }
  public var said: (any Storing<PhoneSaid>)? { nil }
  public var openedBefore: String? { nil }
  public var openedLast: String? { nil }
  public func readFilesAhead() {}
  public func took(_ what: StaticString, _ time: Duration) {}
  public func settled() async {}
  public func holdAnswers() {}
  public func letAnswersGo() {}
  public func whenUnsaved(_ hear: @escaping @Sendable () -> Void) {}

  public func keepJustTheLock(_ on: Bool) async {}

  /// A phone that never tells how deleting ended has nothing to note.
  public func deletionRead(at now: Date) async {}
}

extension StartingPhone {
  public func isFromLockedMenu(at now: Date) async -> Bool { false }
}
