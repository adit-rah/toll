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
}

/// The lock, as starting it needs it.
public protocol StartingLock: LockPart {
  /// There was a lock before this one, and this one has nothing yet.
  var isFirstTime: Bool { get }
  /// Saves what it begins with in one go. Nil is nothing to bring over.
  func begin(with earlier: HandOver?, at now: Date) async
  func look(at now: Date) async
}

public enum LockSeat: Sendable {
  case real(any StartingLock)
  /// Locks nothing. What the earlier version left is then left alone too.
  case standIn(any LockPart)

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

/// What the screens are given. A part that's nil is off.
public struct Started: Sendable {
  public internal(set) var lock: (any LockPart)?
  var realLock: (any StartingLock)?
  public internal(set) var plan: (any PlanPart)?
  public internal(set) var messages: MessageParts?
  public internal(set) var friends: FriendParts?
  public internal(set) var off: Set<AppPart> = []
  /// False while deleting could still erase whatever is set up next.
  public internal(set) var maySetUp = true
  /// What's still on the phone after "Delete everything", to be told.
  public internal(set) var stays: [Saved] = []

  /// Something that was off may be on the next time the app comes to the front.
  var isWorthAnotherTry: Bool { !off.isDisjoint(with: [.folders, .deletion, .handOver]) }
}

/// The phone, as starting needs it. A nil answer is a part that couldn't be started. Nothing here
/// waits on the network.
public protocol StartingPhone: Sendable {
  /// `Folders.prepare`.
  func prepareFolders() async -> Bool
  /// `DeleteEverything.goOn`.
  func finishDeletion(at now: Date) async -> EraseResult?
  func lock() async -> LockSeat?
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
}
