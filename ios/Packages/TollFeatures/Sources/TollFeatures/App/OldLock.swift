import BackgroundTasks
import TollCore
import TollData
import TollScreenTime
import UserNotifications

/// Ends what the earlier version's lock left running. Nothing it saved is changed (`EndedLock`).
@MainActor
enum OldLock {
  private static var ending: Task<Bool, Never>?

  /// False if it couldn't be noted, so a timer could lock again: the person can tap again. Calls
  /// made while it runs, or after it has worked, get the same answer and do nothing more.
  static func end() async -> Bool {
    let task = ending ?? Task { await run() }
    ending = task
    let noted = await task.value
    if !noted { ending = nil }
    return noted
  }

  private nonisolated static func run() async -> Bool {
    let noted = EndedLock.end {
      OldShields.lift()
    }
    UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    BGTaskScheduler.shared.cancelAllTaskRequests()
    await PlaceMonitor.shared.stopWatching()
    return noted
  }
}
