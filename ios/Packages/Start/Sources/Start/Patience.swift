import Foundation
import Synchronization

/// How long the first screen waits for one part before the start goes on without it. It isn't
/// measured, and nothing is lost by it: the part is "still reading", and fills in when it answers.
let partPatience = Duration.milliseconds(500)

/// The lock and what comes before it get longer: nothing else can start without them, and an old iPhone needs a while to bring
/// back its settings. The page with "It's urgent" is there meanwhile.
let lockPatience = Duration.seconds(3)

/// How long someone who opened apps with no lock waits to hear whether they lock again. They're open from
/// the start of it, and iPhone takes 3 seconds to be sure of a no.
let openingPatience = Duration.seconds(6)

/// How long "Delete everything" waits for one part to let go. Something that hangs must not stop it.
let forgetPatience = Duration.seconds(2)

/// Calls once some time has gone by. A test brings its own, so that nothing depends on how busy a computer
/// is.
public struct Countdown: Sendable {
  @TaskLocal public static var current = Self.real
  let after: @Sendable (Duration, @escaping @Sendable () -> Void) -> Void

  /// Not a task: the threads that tasks run on may all be stuck on what's being waited for.
  public static let real = Self { limit, isOver in
    DispatchQueue.global(qos: .userInitiated).asyncAfter(
      deadline: .now() + limit.seconds, execute: isOver)
  }
}

/// What `task` gave, or nil when it's still at work after `limit`. It goes on, and the next return
/// to the front asks it again, so a part is never made twice.
public func soon<T: Sendable>(
  _ task: Task<T, Never>, within limit: Duration, by countdown: Countdown = .current
) async -> T? {
  await withCheckedContinuation { (waiting: CheckedContinuation<T?, Never>) in
    let once = Once(waiting)
    countdown.after(limit) { once.resume(nil) }
    Task {
      once.resume(await task.value)
    }
  }
}

func soon<T: Sendable>(_ task: Task<T, Never>) async -> T? {
  await soon(task, within: partPatience)
}

/// Something to wait for that has nothing to give.
func ending<T: Sendable>(_ task: Task<T, Never>?) -> Task<Void, Never>? {
  task.map { task in Task { _ = await task.value } }
}

/// Comes back when the first of them ends. The others go on.
func firstEnd(of tasks: [Task<Void, Never>]) async {
  await withCheckedContinuation { (waiting: CheckedContinuation<Void?, Never>) in
    let once = Once(waiting)
    for task in tasks { Task { once.resume(await task.value) } }
  }
}

private final class Once<T: Sendable>: Sendable {
  private let waiting: Mutex<CheckedContinuation<T?, Never>?>

  init(_ continuation: CheckedContinuation<T?, Never>) { waiting = Mutex(continuation) }

  func resume(_ value: T?) {
    let one = waiting.withLock { held in
      defer { held = nil }
      return held
    }
    one?.resume(returning: value)
  }
}

extension Duration {
  fileprivate var seconds: Double {
    Double(components.seconds) + Double(components.attoseconds) / 1e18
  }
}
