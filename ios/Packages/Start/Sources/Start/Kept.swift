import Promises
import SavedFiles

/// One set of parts. A deletion starts a new one, so a run that was stuck meanwhile ends up
/// writing into one nobody reads.
final class Kept {
  var lock: LockSeat?
  var doored: DooredLock?
  var plan: (any PlanPart)?
  /// The backup this start came from, until the plan has been told of it.
  var restored: SettingsCopy?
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
}
