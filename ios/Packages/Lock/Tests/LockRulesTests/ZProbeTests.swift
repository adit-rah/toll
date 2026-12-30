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
    for isOld in [true, false] {
      ZProbe.isOld = isOld
      for order in SameBookAgainTests.orders {
        var seen: [String: Int] = [:]
        for _ in 0..<200 { seen[try Self.run(order), default: 0] += 1 }
        for (what, count) in seen.sorted(by: { $0.key < $1.key }) {
          print("PROBE \(isOld ? "content" : "each write") \(order): \(count) times \(what)")
        }
      }
    }
  }
  /// The same bytes again and again, as fast as it goes.
  @Test(arguments: [1, 4]) func stamps(_ threads: Int) throws {
    let place = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: place) }
    let folder = SharedFolder(at: place)
    nonisolated(unsafe) var each = [[[Int]]](repeating: [], count: threads)
    let lock = NSLock()
    let began = ContinuousClock.now
    DispatchQueue.concurrentPerform(iterations: threads) { thread in
          var mine: [[Int]] = []
          let name = "book-\(thread).json"
          for index in 0..<30_000 {
            if index % 7 == 6 { folder.remove(name) }
            _ = folder.put(Data("{\"same\":1}".utf8), at: name)
            if case .file(let parts) = folder.stamp(of: name) { mine.append(parts) }
          }
          lock.withLock { each[thread] = mine }
    }
    let took = began.duration(to: .now)
    let stamps = each.flatMap { $0 }
    let numbers = Set(stamps.map { $0[0] }).count
    let times = stamps.map { $0[1] * 1_000_000_000 + $0[2] }.sorted()
    let gaps = zip(times.dropFirst(), times).map { $0 - $1 }
    print("PROBE stamps, \(threads) at once: \(stamps.count) writes in \(took), \(Set(stamps).count) stamps, \(numbers) inode numbers, \(Set(times).count) times, least gap \(gaps.min() ?? -1) ns, gaps of 0: \(gaps.filter { $0 == 0 }.count), odd nanoseconds \(times.filter { $0 % 1000 != 0 }.count)")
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
