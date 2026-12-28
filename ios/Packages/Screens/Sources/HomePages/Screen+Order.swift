import Foundation
import Promises
import SundayPages
import TrialPages
import Words

/// What "Edit home screen" shows and hides. Tonight's times always stay.
extension Screen {
  /// The parts that sit under tonight's times, in the order they were put in. Last night is the
  /// headline and tomorrow's tasks are one of the times, so those two keep their places.
  mutating func arrangedParts() {
    for part in (now.own[.homeOrder] ?? HomeOrder()).order where shows(part) {
      switch part {
      case .thisWeek: if isQuiet { parts += SleepPages.week(now) }
      case .test: runningTest()
      case .daytimeLock: daytimeCards()
      case .lastNight, .tasks: break
      }
    }
  }

  /// Nothing to report on over a pause or a fault, or once apps are locked.
  private var isQuiet: Bool { now.lock.state == .open || now.lock.state == .due }

  private mutating func runningTest() {
    guard isQuiet, let row = TenDays.homeRow(now) else { return }
    parts.append(.rows([row]))
  }

  func shows(_ part: HomeOrder.Part) -> Bool {
    !(now.own[.homeOrder] ?? HomeOrder()).hidden.contains(part)
  }

  /// Each daytime lock that's on, for someone who asked to see them here. Only while a lock is
  /// coming: under a pause or a fault its hours would read as a promise.
  private mutating func daytimeCards() {
    guard isQuiet, now.lock.outlook.willLock else { return }
    for lock in now.daytime where lock.on {
      let range = Format.range(lock.from, lock.to)
      parts.append(
        .card(
          Card(
            title: words.lockNamed(lock.name),
            detail: words.hours(range, weekdays: lock.weekdays, in: now.calendar),
            opens: "daytime")))
    }
  }
}
