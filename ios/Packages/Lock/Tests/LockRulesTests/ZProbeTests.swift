import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

@Suite(.serialized) struct ZProbeTests {
  typealias Two = TwoAtOnceBreakerTests
  typealias Three = ThreeAtOnceBreakerTests
  @Test func orders() throws {
    ZProbe.isOld = true
    for (isSorted, times) in [(true, 20), (false, 3000)] {
      ZProbe.isSorted = isSorted
      for order in SameBookAgainTests.orders {
        var seen: [String: Int] = [:]
        for _ in 0..<times { seen[try Self.run(order), default: 0] += 1 }
        for (what, count) in seen.sorted(by: { $0.key < $1.key }) {
          print("PROBE \(isSorted ? "same book, same stamp" : "bytes") \(order): \(count) times \(what)")
        }
      }
      print("PROBE the same book again \(ZProbe.again) times, the same bytes \(ZProbe.equal)")
    }
    for isSorted in [true, false] {
      ZProbe.isSorted = isSorted
      for sleeps in [false, true] {
        var wrong: [UInt64] = []
        for seed in 0..<UInt64(700) where try Three.life(seed, sleeps: sleeps, ends: false) != nil {
          wrong.append(seed)
        }
        print("PROBE lives \(isSorted ? "same book, same stamp" : "bytes"), sleeps \(sleeps): \(wrong.count) of 700 wrong \(wrong)")
      }
    }
    ZProbe.isOld = false
    for sleeps in [false, true] {
      var wrong: [UInt64] = []
      for seed in 0..<UInt64(700) where try Three.life(seed, sleeps: sleeps, ends: false) != nil {
        wrong.append(seed)
      }
      print("PROBE lives each write, sleeps \(sleeps): \(wrong.count) of 700 wrong \(wrong)")
    }
  }
  static func run(_ order: SameBookAgainTests.Order) throws -> String {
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
    return lived.broken().map { "\($0) \(phone.timers.keys.sorted())" } ?? "right"
  }
}
