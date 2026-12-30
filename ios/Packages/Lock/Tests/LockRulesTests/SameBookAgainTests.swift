import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// Three looks cross. One was let out and has its timer that locks again, and hasn't written that down yet.
/// Another writes the very same book as before, and stops that timer, which the book doesn't know. The first has
/// to notice that something was written, or apps are open with nothing to lock them again for 4 minutes. These
/// five orders went wrong on a made-up iPhone that told files apart by what's in them.
struct SameBookAgainTests {
  typealias Two = TwoAtOnceBreakerTests
  typealias Three = ThreeAtOnceBreakerTests
  struct Order: Sendable, CustomStringConvertible {
    var description: String
    var moment: Two.Moment
    var commands: [LockCommand?]
    /// Who goes on for how many calls, by their number among those still there.
    var steps: String
  }
  static let orders: [Order] = [
    Order(
      description: "468", moment: .before, commands: [.lockNow(from: .app), .unlockForHelp, nil],
      steps: "0 35,1 12,2 13,0 1,0 1,1 2,0 2,0 9,1 20,0 1,0 2,0 20,0 20,0 5,0 1"),
    Order(
      description: "615", moment: .locking, commands: [nil, .resume, .unlockForHelp],
      steps: "0 1,1 38,2 19,1 9,0 5,0 2,0 3,0 3,1 1,0 1,0 1,0 9,0 3,1 20,1 9"),
    Order(
      description: "17", moment: .relocking, commands: [.unlockForHelp, nil, nil],
      steps: "0 10,1 3,2 29,0 2,0 5,1 20,20 s,1 3,1 3,0 1,1 3,0 20,0 20,0 9,0 1"),
    Order(
      description: "422", moment: .early, commands: [nil, .unlock(.urgent), nil],
      steps: "0 19,1 25,2 8,2 5,2 2,1 1,1 20,2 1,0 1,2 5,0 3,2 1,2 1,1 20,0 5"),
    Order(
      description: "474", moment: .relocking,
      commands: [.setUsual(Two.hours), .unlockForHelp, .skipTonight],
      steps: "0 25,1 8,2 3,20 s,0 3,1 20,0 1,0 1,1 9,0 1,0 1,0 3,0 3,0 5,0 1"),
  ]

  @Test(arguments: orders) func theyLockAgain(_ order: Order) throws {
    let base = try Two.lived(order.moment)
    base.phone.ticks = Ticks(boot: "0", seconds: 1e6)
    base.ask(nil)
    let lived = Lived(copying: base)
    let phone = try #require(lived.phone as? MadeUpIPhone)
    phone.now = lived.now
    var left = order.commands
    var lanes: [Lane] = []
    for step in order.steps.split(separator: ",") {
      let parts = step.split(separator: " ")
      let count = try #require(Int(parts[0]))
      guard let calls = Int(parts[1]) else {
        Three.pass(lived, phone, Double(count))
        Three.hear(lived, phone)
        continue
      }
      if !left.isEmpty {
        let isApp = lanes.isEmpty
        lanes.append(
          Three.start(.init(isApp ? .app : .tap, left.removeFirst()), on: phone, isApp: isApp))
      }
      // By now one that noticed takes more calls than it did then, so there may be more of them.
      if count < lanes.count { lanes[count].goOn(calls) }
      if left.isEmpty { lanes.removeAll { $0.isOver } }
    }
    for lane in lanes { lane.goOn() }
    #expect(lived.broken() == nil)
  }
}
