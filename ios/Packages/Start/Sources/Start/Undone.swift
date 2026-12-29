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
  func told(
    _ mind: (any LockInMind)?, over lock: any StartingLock, at now: Date, in calendar: Calendar
  ) -> Undone? {
    guard !isOver(now, next: lock.status(at: now).span, calendar) else { return nil }
    let after = mind?.after(one.command, at: now)
    if let mind, after?.lock.isJust(mind, at: now) == true { return nil }
    var told = self
    if case .refused(let no, _) = after?.answer ?? lock.would(one.command, at: now) {
      told.why = no
    } else if why != .tooManyLockTimes {
      // It would work now, so whatever stood in the way then doesn't. Only iPhone counts its own timers.
      told.why = .notDone
    }
    return told
  }
}

extension Undone {
  /// The night or the day it was for is. `next` is the night the lock is at.
  private func isOver(_ now: Date, next: Span?, _ calendar: Calendar) -> Bool {
    if one.command.isAboutToday { return !calendar.isDate(one.at, inSameDayAs: now) }
    guard one.command.isAboutTonight else { return false }
    let night = Night(containing: one.at, in: calendar)
    return Night(containing: next?.lock ?? now, in: calendar) != night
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
