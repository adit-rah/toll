import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// The app ends after iPhone has taken the timer and before the first app is open. They tapped "It's urgent",
/// and only iPhone's timers wake the lock from there.
struct OutNeverOpenedBreakerTests {
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp])
  func theyGetOutAllTheSame(_ way: LockCommand) throws {
    let before = Lived(onIPhone: true)
    try before.go(7, 14)
    before.begin()
    before.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    before.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    before.use(to: try before.date(8, 1))
    var stay: [String] = []
    for left in 0..<60 {
      let lived = Lived(copying: before)
      let phone = try #require(lived.phone as? MadeUpIPhone)
      phone.now = lived.now
      phone.steps = left
      nonisolated(unsafe) let disk = phone
      _ = BareWayOut(phone, disk: { disk }).open(at: lived.now, in: lived.calendar, way)
      let isOver = phone.isAlive()
      phone.steps = nil
      // Without the timer or the mark nothing says that they tapped.
      let isKnown =
        phone.files[LockFiles.out] != nil || phone.timers.keys.contains { $0.hasPrefix("wayout.") }
      if isKnown, lived.isShut {
        let tap = lived.now
        lived.use(to: tap + 150)
        if lived.isShut { stay.append("\(left)") }
      }
      if isOver { break }
    }
    #expect(stay.isEmpty, "still locked after half their time, ended after \(stay) calls")
  }
}
