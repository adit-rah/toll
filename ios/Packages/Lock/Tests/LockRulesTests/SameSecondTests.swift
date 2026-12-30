import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// Two ways out in the same second, such as a tap on the locked app and one in the app.
struct SameSecondTests {
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp, .imUp])
  func oneThatEndsDoesntEndTheOther(_ way: LockCommand) throws {
    let phone = CountedPhone()
    let tap = Date(timeIntervalSince1970: 1_765_000_000)
    phone.within { $0.now = tap }
    for _ in 0..<2 {
      _ = BareWayOut(phone, clock: { tap }, disk: { phone }, look: {}).open(
        at: tap, in: .current, way)
    }
    let file = try #require(phone.within { $0.files[LockFiles.out] })
    let names = LockBook.waysOut(String(decoding: file, as: UTF8.self))
    #expect(names.count == 2 && Set(names).count == 2, "\(names)")
    // Each still says when, and which it was.
    let (_, timers) = LockBook.timers(after: way, tappedAt: tap, in: .current)
    let timer = try #require(timers.first)
    #expect(names.allSatisfy { $0.hasPrefix(timer.name + ".") && LockBook.isOver($0) })
    #expect(names.allSatisfy { LockBook.endOfWayOut($0) == LockBook.endOfWayOut(timer.name) })
  }
}
