import Foundation
import Promises
import Words

/// What "Edit home screen" shows and hides. Tonight's times always stay.
extension Screen {
  func shows(_ part: HomeOrder.Part) -> Bool {
    !(now.own[.homeOrder] ?? HomeOrder()).hidden.contains(part)
  }

  /// Each daytime lock that's on, for someone who asked to see them here. Only while a lock is
  /// coming: under a pause or a fault its hours would read as a promise.
  mutating func daytimeCards() {
    let isQuiet = now.lock.state == .open || now.lock.state == .due
    guard shows(.daytimeLock), isQuiet, now.lock.outlook.willLock else { return }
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
