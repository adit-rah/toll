import Foundation
import Pages
import Promises
import SundayPages
import TrialPages
import Words

/// What "Edit home screen" shows and hides. Tonight's times always stay.
extension Screen {
  /// The parts that sit under tonight's times, in the order they were put in. Last night is the
  /// headline, so it keeps its place. What was written for today only shows by day.
  mutating func arrangedParts(today: Bool = false) {
    for part in (now.own[.homeOrder] ?? HomeOrder()).order where shows(part) {
      switch part {
      case .thisWeek: if isQuiet { parts += SleepPages.week(now) }
      case .test: runningTest()
      case .daytimeLock: daytimeCards()
      case .tasks: if today { todaysTasks() }
      case .lastNight: break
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
