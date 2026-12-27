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
  /// Nil until someone needs it.
  private let gate = Mutex<Gate?>(nil)
  private let isUnfinished: @Sendable () -> Bool
  let disk: any Disk

  /// Shut from the first moment when a deletion was cut off. Some who keep a file ask for it before the
  /// start has gone on with that, and what they'd read is about to be erased.
  init(disk: any Disk = PhoneDisk(), isUnfinished: @escaping @Sendable () -> Bool) {
    self.disk = disk
    self.isUnfinished = isUnfinished
  }

  var now: Gate {
    if let gate = gate.withLock({ $0 }) { return gate }
    // Not in the lock, so that a slow disk never holds back `shut`.
    let isShut = isUnfinished()
    return gate.withLock { gate in
      if let gate { return gate }
      let new = Gate()
      if isShut { new.shut() }
      gate = new
      return new
    }
  }
  /// Whether a deletion is known to be at work. Only from memory: whoever wants out waits for no file.
  var isKnownShut: Bool { gate.withLock { $0 }?.isOpen == false }
  var files: KeptFiles { KeptFiles(disk: disk) { [self] in now.waiting } }

  /// Stays shut until `deleting` has been through.
  func shut() {
    let gate = gate.withLock { gate in
      let now = gate ?? Gate()
      gate = now
      return now
    }
    gate.shut()
  }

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
