import Foundation

/// A thread for work that may never come back: the lock's file, Screen Time, a disk. Swift's own threads
/// are as few as the processor's cores, and a tap needs one to be answered. One that's stuck here holds
/// only what's behind it in the same line.
public final class OwnThread: TaskExecutor, Sendable {
  private let queue: DispatchQueue

  public init(_ name: String) { queue = DispatchQueue(label: name, qos: .userInitiated) }

  public func enqueue(_ job: consuming ExecutorJob) {
    let job = UnownedJob(job)
    queue.async { [self] in job.runSynchronously(on: asUnownedTaskExecutor()) }
  }
}

/// The lock's, one of each for the one start the app has.
struct LockThreads: Sendable {
  /// Everything that's asked of the lock.
  let lock = OwnThread("lock")
  /// Whoever wants out is never behind any of that.
  let wayOut = OwnThread("way out")
  /// Opening apps without the lock, which may be what the way out is stuck on.
  let withoutLock = OwnThread("open without the lock")
  /// The copy of the lock's settings for a new iPhone.
  let settings = OwnThread("lock's settings")
  /// Where what iPhone last said is read and written, in the order it was asked.
  let said = OwnThread("what iPhone said")
  /// The plan, read before a page asks for it. It may have to wait for the lock.
  let plan = OwnThread("the plan")
  /// The parts' own files, for the same reason.
  let files = OwnThread("the parts' files")
}
