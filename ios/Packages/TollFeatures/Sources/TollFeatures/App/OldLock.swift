import BackgroundTasks
import TollCore
import TollData
import TollScreenTime
import UserNotifications

/// Ends what the earlier version's lock left running. Nothing it saved is changed (`EndedLock`).
enum OldLock {
  /// False if it couldn't be noted, so a timer could lock again: the person can tap again.
  static func end() async -> Bool {
    let noted = EndedLock.end {
      OldShields.lift()
    }
    UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    BGTaskScheduler.shared.cancelAllTaskRequests()
    await PlaceMonitor.shared.sync([])
    return noted
  }
}
