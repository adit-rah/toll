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

  /// Everything that's asked of the lock.
  static let lock = OwnThread("lock")
  /// Whoever wants out is never behind any of that.
  static let wayOut = OwnThread("way out")
  /// Opening apps without the lock, which may be what the way out is stuck on.
  static let withoutLock = OwnThread("open without the lock")
  /// Whether the menu on a locked app opened this one.
  static let menu = OwnThread("menu on a locked app")
  /// The copy of the lock's settings for a new iPhone.
  static let settings = OwnThread("lock's settings")
}
