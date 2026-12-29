import Foundation
import Promises

/// The lock's "no", for the pages.
struct RefusalSaid {
  let why: LockAnswer.Refusal
  let state: LockState
  /// When a page first had it. One that comes after the page has turned is kept until then.
  var at: Date?
  var isLate = false

  /// How long it stays on screen.
  static let lasts: TimeInterval = 60

  func isShown(at now: Date, state: LockState) -> Bool {
    guard let at else { return true }
    return now.timeIntervalSince(at) < Self.lasts && (isLate || state == self.state)
  }
}

extension FactKey where Value == LockAnswer.Refusal {
  static var refused: Self { .init("lock.refused") }
  /// The same, when it came after its page had turned: whichever page is open says it.
  static var refusedLate: Self { .init("lock.refusedLate") }
}

extension AppHost {
  /// Only the host whose pages are on the screen hears what the lock finds out after it has answered.
  func hearTheLock() {
    starter.hears.tell(
      LockHears.Who(
        refused: { [weak self] command, at, why in
          Task { @MainActor in self?.lockRefused(command, sent: at, why) }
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
  private func lockRefused(_ command: LockCommand, sent at: Date, _ why: LockAnswer.Refusal) {
    started.plan?.lockRefused(command, asked: at, at: clock())
    saysLate(why)
    lookAgain()
    replan()
  }

  func saysLate(_ why: LockAnswer.Refusal) {
    guard let state = started.lock?.status(at: clock()).state else { return }
    refusal = RefusalSaid(why: why, state: state, isLate: true)
  }

  /// What iPhone is to show goes by what the lock did and never by what it was asked.
  var isLockAhead: Bool { (started.lock as? DooredLock)?.ahead?.isAhead == true }

  private func lockCaughtUp() {
    guard waitsForLock else { return }
    waitsForLock = false
    replan()
  }

  func addRefusal(to snapshot: inout Snapshot) {
    guard let refusal, refusal.isShown(at: snapshot.now, state: snapshot.lock.state) else {
      refusal = nil
      return
    }
    let at = refusal.at ?? snapshot.now
    let fact = Fact(
      refusal.why, source: .told, asOf: at, ends: at.addingTimeInterval(RefusalSaid.lasts))
    snapshot.facts[.refused] = fact
    if refusal.isLate { snapshot.facts[.refusedLate] = fact }
  }
}
