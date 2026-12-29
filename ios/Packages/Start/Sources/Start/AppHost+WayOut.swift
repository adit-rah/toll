import Foundation
import Promises

/// How long someone who wants out waits for the lock. After that apps open without it: it may be stuck on
/// something that never answers.
let wayOutPatience = Duration.seconds(1)

extension AppHost {
  /// "It's urgent", or reaching for help. Nil when the lock didn't answer in time and apps opened without
  /// it. The lock is still asked, and counts it whenever it can.
  func wayOut(
    _ command: LockCommand, at now: Date, _ find: @escaping @MainActor () async -> (any LockPart)?
  ) async -> LockAnswer? {
    let asking = Task { @MainActor in await find()?.send(command, at: now) }
    let inTime = await soon(asking, within: wayOutPatience)
    if let answer = inTime ?? nil { return answer }
    // Its last answer was from before this, so no page goes by it. Nor does one say when apps lock again
    // before iPhone has taken the timer, which may be seconds from now.
    isLockSilent = inTime == nil
    mayNotLock = true
    if isLockSilent { lookAgain() }
    await openAnyway(at: now)
    lookAgain()
    guard isLockSilent else { return nil }
    Task { [weak self] in
      let answer = await asking.value
      guard let self else { return }
      // The five minutes may be over by now, and it goes by when it was asked.
      await started.lock?.look(at: clock())
      isLockSilent = false
      if answer != nil { mayNotLock = false }
      lookAgain()
    }
    return nil
  }

  func openAnyway(at now: Date) async {
    mayNotLock = await starter.openAnyway(at: now, in: calendar()) == nil
  }
}
