import Foundation
import Promises

/// The lock's "no" to the last tap, for the page that asked.
struct RefusalSaid {
  let why: LockAnswer.Refusal
  let state: LockState
  let at: Date

  /// How long it stays on screen.
  static let lasts: TimeInterval = 60
}

extension AppHost {
  /// Only the host whose pages are on the screen hears what the lock finds out after it has answered.
  func hearTheLock() {
    starter.hears.tellTime({ [clock, calendar] in (clock(), calendar()) }, isOnScreen: true)
    starter.hears.tell(
      LockHears.Who(
        refused: { [weak self] command, at in
          Task { @MainActor in self?.lockRefused(command, at) }
        },
        changed: { [weak self] in
          Task { @MainActor in
            self?.lookAgain()
            self?.replan()
          }
        },
        caughtUp: { [weak self] in Task { @MainActor in self?.lockCaughtUp() } }))
  }

  /// The page has turned since. They're told on whichever they're on, and nothing says it's done.
  private func lockRefused(_ command: LockCommand, _ at: Date) {
    started.plan?.lockRefused(command, asked: at, at: clock())
    lookAgain()
    replan()
  }

  /// What iPhone is to show goes by what the lock did and never by what it was asked.
  var isLockAhead: Bool { (started.lock as? DooredLock)?.ahead?.isAhead == true }

  private func lockCaughtUp() {
    guard waitsForLock else { return }
    waitsForLock = false
    replan()
  }

  func addRefusal(to snapshot: inout Snapshot) {
    let now = snapshot.now
    if let refusal, now.timeIntervalSince(refusal.at) < RefusalSaid.lasts,
      snapshot.lock.state == refusal.state
    {
      snapshot.facts[.lockRefused] = Self.said(refusal.why, refusal.at)
      return
    }
    refusal = nil
    guard let ahead = (started.lock as? DooredLock)?.ahead,
      let undone = ahead.undone(at: now, in: snapshot.calendar)
    else {
      undoneSeen = nil
      return
    }
    if undoneSeen?.id != undone.id { undoneSeen = (undone.id, nil) }
    // It waits until a page has had it, and then stays as long as any other.
    let at = undoneSeen?.at ?? now
    guard now.timeIntervalSince(at) < RefusalSaid.lasts else { return }
    snapshot.facts[.lockRefused] = Self.said(undone.why, at)
    snapshot.facts[.lockRefusedLate] = Self.said(undone.why, at)
  }
  private static func said(_ why: LockAnswer.Refusal, _ at: Date) -> Fact<LockAnswer.Refusal> {
    Fact(why, source: .told, asOf: at, ends: at.addingTimeInterval(RefusalSaid.lasts))
  }
}
