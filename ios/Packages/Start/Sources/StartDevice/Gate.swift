import Foundation
import Keeping
import SavedFiles
import Synchronization

/// What the parts of one start write through. Shut when they're let go.
final class Gate: Sendable {
  /// What they couldn't save yet. It goes with them.
  let waiting: Waiting
  private let open = Mutex(true)

  init(clock: @escaping @Sendable () -> Date = { Date() }) { waiting = Waiting(clock: clock) }

  var isOpen: Bool { open.withLock { $0 } }
  func shut() {
    open.withLock { $0 = false }
    waiting.shut()
  }
}

/// The gate of the start that's in, and the one way to the disk for those who outlive it.
final class Gates: Sendable {
  private let gate = Mutex(Gate())

  var now: Gate { gate.withLock { $0 } }
  var files: KeptFiles { KeptFiles { [self] in now.waiting } }

  /// Stays shut until `deleting` has been through.
  func shut() { now.shut() }

  /// Runs what deletes. Only once the files are gone is there a gate again, so nothing that's said
  /// meanwhile outlives them.
  func deleting(_ work: @Sendable () async -> EraseResult?) async -> EraseResult? {
    let before = now
    let wasShut = !before.isOpen
    let result = await work()
    // With no answer there was nothing to delete.
    if wasShut, result?.canStartAgain != false {
      gate.withLock { if $0 === before { $0 = Gate() } }
    }
    return result
  }
}
