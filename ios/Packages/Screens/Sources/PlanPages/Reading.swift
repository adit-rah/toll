import Foundation
import Promises
import SetupPages
import Words

/// What a page says about a line. Every time comes from the plan.
extension LockOutlook {
  /// A night skipped keeps its time: the next one locks then.
  var keepsItsTime: Bool {
    if case .wontLock(.skipped) = self { return true }
    return willLock
  }
}

extension Snapshot {
  /// The clock time of one of the plan's or the lock's moments, where they are.
  func timeOfDay(_ date: Date) -> TimeOfDay {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
  }

  func name(of kind: PlanLineKind, _ words: PlanPageWords) -> Phrase {
    switch kind {
    case .lock: lock.outlook.keepsItsTime ? words.lockName(lock.apps) : words.nightLock
    case .unlock: words.shared.wakeUp
    case .alarm: words.alarm
    case .goOutside:
      facts.value(.opensCurtains, at: now) == true ? words.openTheCurtains : words.shared.goOutside
    case .lastCoffee: words.shared.lastCoffee
    case .freeTime: words.shared.freeTime
    case .dimLights: words.shared.dimTheLights
    case .tomorrowsTasks: words.shared.writeTomorrowsTasks
    case .reminder: words.shared.reminder
    }
  }

  /// Friday's and Saturday's time, when it isn't the usual one.
  func weekendTime(of kind: PlanLineKind) -> TimeOfDay? {
    let other = plan?.weekend?.first { $0.kind == kind }?.time
    return other == plan?.line(kind)?.time ? nil : other
  }

  /// Once apps are locked, a page may say the lock's own two times and no other.
  func maySay(_ time: TimeOfDay) -> Bool {
    guard lock.isNight else { return true }
    guard let span = lock.span else { return false }
    return [span.lock, span.unlock].contains { timeOfDay($0) == time }
  }
}

extension Snapshot {
  func lockDetail(_ words: PlanPageWords) -> Phrase {
    Setup.holdsLock(self) ? words.shared.setupIsntFinished : words.lockDetail(lock)
  }
}
