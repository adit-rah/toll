import Foundation
import Promises

/// The lock's "no" to the last tap, for the page that asked.
struct RefusalSaid {
  let why: LockAnswer.Refusal
  let state: LockState
  /// When it was tapped.
  let asked: Date
  /// When the "no" came, which may be long after. It's said from then on.
  let at: Date
  /// A setting that was refused is still refused however the lock is a moment later.
  var setting: LockCommand?
  /// Said on every page, as what comes too late for its own.
  var isLate = false

  func isSaid(at now: Date, state: LockState) -> Bool {
    now.timeIntervalSince(at) < Self.lasts && (setting != nil || self.state == state)
  }

  /// How long it stays on screen.
  static let lasts: TimeInterval = 60
}

extension AppHost {
  /// Only the host whose pages are on the screen hears what the lock finds out after it has answered.
  func hearTheLock() {
    starter.hears.tellTime(clock, isOnScreen: true)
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

  /// A page is in front of someone, with that on it.
  func sawLateNews(_ snapshot: Snapshot) {
    guard !isAway, snapshot.facts[.lockRefusedLate] != nil,
      let ahead = (started.lock as? DooredLock)?.ahead,
      let undone = ahead.undone(at: snapshot.now)
    else { return }
    ahead.saw(undone, at: snapshot.now)
  }
}
