import Foundation
import Promises

/// Something that was answered, and that the lock then didn't do. Only what was asked is kept. Whether
/// there's still something to say, and what, is worked out from how the lock is when a page is drawn.
struct Undone {
  let id: Int
  private let one: LockAsked.One
  /// What the lock said then.
  private(set) var why: LockAnswer.Refusal

  /// `why` is nil when it wasn't even asked again.
  init(_ one: LockAsked.One, _ why: LockAnswer.Refusal?, id: Int) {
    (self.id, self.one, self.why) = (id, one, why ?? .notDone)
  }

  /// Nil when it's as they asked after all, or can't be any more.
  func told(_ mind: (any LockInMind)?, over lock: any StartingLock, at now: Date) -> Undone? {
    guard !isOver(mind, now) else { return nil }
    let after = mind?.after(one.command, at: now)
    var told = self
    if case .refused(let no, _) = after?.answer ?? lock.would(one.command, at: now) {
      told.why = no
    } else if let mind, after?.lock.isJust(mind, at: now) == true {
      return nil
    } else if why != .tooManyLockTimes {
      // It would work now, so whatever stood in the way then doesn't. Only iPhone counts its own timers.
      told.why = .notDone
    }
    return told
  }
}

extension Undone {
  /// The evening or the hours it was for have ended. That's the lock's own rule, and these two commands are
  /// refused as late for nothing else.
  private func isOver(_ mind: (any LockInMind)?, _ now: Date) -> Bool {
    let same: LockCommand
    switch one.command {
    case .skipDaytimeToday(let id), .unskipDaytime(let id): same = .unskipDaytime(id)
    case let command where command.isAboutTonight: same = .useUsualTonight
    default: return false
    }
    guard case .refused(.tooLate, _) = mind?.after(same, at: now, asked: one.at)?.answer else {
      return false
    }
    return true
  }
}

extension Optional where Wrapped == Undone {
  /// Whatever comes of that, the older one has nothing more to say.
  mutating func isAskedAgain(by command: LockCommand) {
    if self?.isAbout(command) == true { self = nil }
  }
}

extension Undone {
  fileprivate func isAbout(_ command: LockCommand) -> Bool {
    one.command.isAboutTheSame(as: command)
  }
}
