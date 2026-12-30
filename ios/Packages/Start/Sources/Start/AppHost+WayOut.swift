import Foundation
import Promises

/// How long someone who wants out waits for the lock. After that apps open without it: it may be stuck on
/// something that never answers.
let wayOutPatience = Duration.seconds(1)
/// "5 minutes" opens nothing for a minute, so after this it only says that it didn't work.
let fiveMinutesPatience = Duration.seconds(2)

extension AppHost {
  /// "It's urgent", "I'm up", reaching for help, or "5 minutes". Nil when the lock didn't answer in time.
  /// It's still asked, and says how it is whenever it can.
  func wayOut(
    _ command: LockCommand, at now: Date, _ find: @escaping @MainActor () async -> (any LockPart)?
  ) async -> LockAnswer? {
    let asking = Task { @MainActor in await find()?.send(command, at: now) }
    let inTime = await soon(
      asking, within: command.isWayOut ? wayOutPatience : fiveMinutesPatience,
      by: starter.countdown)
    if let answer = inTime ?? nil { return answer }
    if command.isWayOut {
      // Its last answer was from before this, so no page goes by it. Nor does one say when apps lock again
      // before iPhone has taken the timer, which may be seconds from now.
      isLockSilent = inTime == nil
      mayNotLock = true
      if isLockSilent { lookAgain() }
      await openAnyway(command, at: now)
    } else if let state = started.lock?.status(at: now).state {
      refusal = RefusalSaid(why: .notDone, state: state, asked: now, at: clock())
    }
    lookAgain()
    guard inTime == nil else { return nil }
    Task { [weak self] in
      let answer = await asking.value
      guard let self else { return }
      if command.isWayOut {
        // The five minutes may be over by now, and it goes by when it was asked.
        await started.lock?.look(at: clock())
        isLockSilent = false
        if answer != nil { mayNotLock = false }
      } else if refusal?.why == .notDone {
        refusal = nil
      }
      lookAgain()
    }
    return nil
  }

  func openAnyway(_ way: LockCommand, at now: Date) async {
    mayNotLock = await starter.openAnyway(way, at: now, in: calendar()) == nil
  }
}
