import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// A night and a daytime lock that end minutes apart, in an hour the clock says twice. Each has a timer
/// of its own that opens it.
struct TwoEndsTests {
  /// How long before the clocks go back each ends, in minutes.
  @Test(arguments: ClocksChangeTests.back, [(15, 30), (30, 15), (5, 20)])
  func bothOpen(change: ClocksChangeTests.Change, ends: (Int, Int)) throws {
    for second in [false, true] {
      let lived = Lived(change.zone, onIPhone: true)
      let at = try change.moment()
      try #require(lived.phone as? MadeUpIPhone).meansTheSecond = second
      lived.now = at - 12 * 3600
      func clock(_ minutes: Int) -> TimeOfDay {
        let parts = lived.calendar.dateComponents(
          [.hour, .minute], from: at - Double(minutes) * 60)
        return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
      }
      lived.begin()
      lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
      lived.send(
        .setUsual(UsualHours(every: .init(lock: clock(ends.0 + 420), unlock: clock(ends.0)))))
      let id = UUID()
      lived.send(
        .saveDaytime(
          DaytimeLock(
            id: id, name: "", weekdays: Set(1...7), from: clock(ends.1 + 120), to: clock(ends.1))))
      lived.send(.choose(AppChoice(data: Data([9]), count: 1), for: id))
      while lived.now < at + 3 * 3600 {
        lived.use(to: lived.now + 300)
        let wrong = lived.broken()
        #expect(wrong == nil, "\(change) \(ends) \(second) at \(lived.now)")
        if wrong != nil { return }
        if lived.now == at - 3600 { #expect(lived.phone.shut.count == 2) }
      }
      #expect(!lived.isShut)
    }
  }
}
