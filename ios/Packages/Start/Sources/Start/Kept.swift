import Promises
import SavedFiles

/// One set of parts. A deletion starts a new one, so a run that was stuck meanwhile ends up
/// writing into one nobody reads.
final class Kept {
  var lock: LockSeat?
  var doored: DooredLock?
  /// The earlier app being cleared away.
  var tidied: Task<Void, Never>?
  /// What the last opening left of what was asked of the lock, being taken over.
  var takingLeft: Task<Void, Never>?
  var choosing: Task<Void, Never>?
  var plan: (any PlanPart)?
  /// The lock was begun from the earlier version, which never asked about health.
  var isFromEarlier = false
  /// The saved settings, if the lock had to be given them.
  var copy: SettingsCopy?
  var messages: MessageParts?
  var friends: FriendParts?
  /// The folders and an unfinished deletion, which come before anything else.
  var clearing: Task<Cleared, Never>?
  /// The lock taking over and looking, which waits for files that another program may hold.
  var readying: Task<Readied, Never>?
  /// Parts still being made.
  var planning: Task<(any PlanPart)?, Never>?
  var writing: Task<MessageParts?, Never>?
  var meeting: Task<FriendParts?, Never>?
  /// The steps above whose late "no" has been asked a second time.
  var askedAgain: Set<AnyKeyPath> = []
  /// Three that no page waits for.
  var saving: Task<Void, Never>?
  var filling: Task<Void, Never>?
  var asking: Task<Bool, Never>?
}

struct Cleared: Sendable {
  var isCovered: Bool
  var deletion: EraseResult?
}

struct Readied: Sendable {
  var seat: LockSeat?
  /// There is a lock, and it couldn't take over or look.
  var isRefused = false
  /// An earlier start gave up on it. It's ready now, and its look may be old.
  var isLate = false
}
