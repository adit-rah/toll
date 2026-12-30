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

  func isStillSo(_ now: LockState) -> Bool { setting != nil || state == now }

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

  func addRefusal(to snapshot: inout Snapshot) {
    let now = snapshot.now
    // On whichever page is open, and at night too: it's gone if they close the app now.
    if (started.lock as? DooredLock)?.ahead?.unsaved.isEmpty == false {
      snapshot.facts[.lockUnsaved] = Fact(true, source: .told, asOf: now)
    }
    if let refusal, now.timeIntervalSince(refusal.at) < RefusalSaid.lasts,
      refusal.isStillSo(snapshot.lock.state)
    {
      snapshot.facts[.lockRefused] = Self.said(refusal.why, refusal.at)
      if refusal.isLate {
        snapshot.facts[.lockRefusedLate] = Self.said(refusal.why, refusal.at)
      }
      return
    }
    refusal = nil
    guard let ahead = (started.lock as? DooredLock)?.ahead,
      let undone = ahead.undone(at: now)
    else { return }
    // It waits until a page has had it, and then stays as long as any other.
    let at = undone.seen ?? now
    snapshot.facts[.lockRefused] = Self.said(undone.why, at)
    snapshot.facts[.lockRefusedLate] = Self.said(undone.why, at)
  }
  /// A page is in front of someone, with that on it.
  func sawLateNews(_ snapshot: Snapshot) {
    guard !isAway, snapshot.facts[.lockRefusedLate] != nil,
      let ahead = (started.lock as? DooredLock)?.ahead,
      let undone = ahead.undone(at: snapshot.now)
    else { return }
    ahead.saw(undone, at: snapshot.now)
  }
  private static func said(_ why: LockAnswer.Refusal, _ at: Date) -> Fact<LockAnswer.Refusal> {
    Fact(why, source: .told, asOf: at, ends: at.addingTimeInterval(RefusalSaid.lasts))
  }
}
