import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// What's left on the disk of a way out, on a phone that then goes on until the next noon with only its own
/// timers to wake the lock.
struct OutMarkBreakerTests {
  private static func setUp(_ day: Int = 7, _ hour: Int = 23, _ minute: Int = 40) throws -> Lived {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.phone.ticks = Ticks(boot: "0", seconds: 1e6)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    use(lived, to: try lived.date(day, hour, minute))
    return lived
  }
  private static func iPhone(_ lived: Lived) throws -> MadeUpIPhone {
    try #require(lived.phone as? MadeUpIPhone)
  }
  /// Time goes by. The first thing wrong on the way.
  @discardableResult
  private static func use(_ lived: Lived, to end: Date, by minutes: Double = 1) -> String? {
    var wrong: String?
    while lived.now < end {
      let next = min(end, lived.now + minutes * 60)
      lived.phone.ticks?.seconds += next.timeIntervalSince(lived.now)
      lived.now = next
      lived.phone.now = next
      lived.hear()
      if let broken = lived.broken() { wrong = wrong ?? "\(broken) at \(next)" }
    }
    return wrong
  }
  private static func bareWayOut(_ lived: Lived) throws -> BareWayOut {
    let phone = try iPhone(lived)
    phone.now = lived.now
    // Nobody else is at it meanwhile.
    nonisolated(unsafe) let disk = phone
    return BareWayOut(phone, disk: { disk })
  }
  private static let ways: [LockCommand] = [.unlock(.urgent), .unlockForHelp, .imUp]

  /// The app ends after any of its calls, and the monitor looks half a minute later. It can end too.
  @Test(arguments: 0..<3) func endedAnywhere(_ way: Int) throws {
    let before = try Self.setUp()
    let way = Self.ways[way]
    var wrong: [String] = []
    for left in 0..<40 {
      let lived = Lived(copying: before)
      lived.phone.steps = left
      _ = try Self.bareWayOut(lived).open(at: lived.now, in: lived.calendar, way)
      let isOver = lived.phone.isAlive()
      lived.phone.steps = nil
      for again in [nil, 0, 1, 2, 3, 5, 8, 12, 16] as [Int?] {
        let next = Lived(copying: lived)
        let isMarked = try Self.iPhone(next).files[LockFiles.out] != nil
        let tapped = next.now
        next.now += 30
        next.phone.ticks?.seconds += 30
        next.phone.steps = again
        next.ask(nil, .place)
        next.phone.steps = nil
        if again != nil { next.ask(nil, .place) }
        let what = "\(way) ended after \(left), the look after \(again.map(String.init) ?? "-")"
        if isMarked, next.isShut { wrong.append("\(what): shut") }
        let lasts: TimeInterval = way == .unlockForHelp ? 3540 : 270
        if let broken = Self.use(next, to: tapped + lasts) { wrong.append("\(what): \(broken)") }
        if isMarked, next.isShut { wrong.append("\(what): shut before its time") }
        if let broken = Self.use(next, to: tapped + lasts + 120) {
          wrong.append("\(what): \(broken)")
        }
        if !next.isShut { wrong.append("\(what): open after its time") }
        if let broken = Self.use(next, to: try next.date(8, 12), by: 10) {
          wrong.append("\(what): \(broken)")
        }
        if next.isShut { wrong.append("\(what): shut at noon") }
      }
      if isOver { break }
    }
    #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(8).joined(separator: "\n"))")
  }

  /// A file that's old, damaged, or from a clock that was wrong is there as apps lock. They're shut all
  /// the same, or for no longer than a way out open.
  @Test func leftFromAnotherTime() throws {
    let before = try Self.setUp(7, 23, 5)
    let end = Int(before.now.timeIntervalSince1970)
    var names = ["", "wayout", "wayout.", "wayout.x", "wayout.17", "relock.1", "\u{0}\u{0}", "{}"]
    for by in [-20, -9, -2, -1, 1, 2, 9, 40].map({ $0 * 43_200 }) + [-3600, -300, 0, 300, 360] {
      for word in ["", ".help", ".up", ".soon"] { names.append("wayout.\(end + by)\(word)") }
    }
    names.append("wayout.999999999999999")
    var wrong: [String] = []
    for name in names {
      for isRestarted in [false, true] {
        for canWrite in [true, false] {
          let lived = Lived(copying: before)
          let phone = try Self.iPhone(lived)
          phone.files[LockFiles.out] = Data(name.utf8)
          if isRestarted { phone.ticks = Ticks(boot: "1", seconds: 60) }
          phone.canWrite = canWrite
          let what = "\(name.debugDescription) \(isRestarted) \(canWrite)"
          let half = try lived.date(7, 23, 30)
          if let broken = Self.use(lived, to: half) { wrong.append("\(what): \(broken)") }
          phone.canWrite = true
          lived.ask(nil, .place)
          if let broken = Self.use(lived, to: try lived.date(8, 0, 40)) {
            wrong.append("\(what): \(broken)")
          }
          if !lived.isShut { wrong.append("\(what): open at 0:40") }
          if phone.files[LockFiles.out] != nil { wrong.append("\(what): still there") }
          if let broken = Self.use(lived, to: try lived.date(8, 12), by: 10) {
            wrong.append("\(what): \(broken)")
          }
          if lived.isShut { wrong.append("\(what): shut at noon") }
        }
      }
    }
    #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(12).joined(separator: "\n"))")
  }

  /// Screen Time takes no timer from the app, which ends after the second way out. The longer one of the
  /// two is what they were told.
  @Test(arguments: 0..<3, 0..<3) func twoWithinAMinute(_ first: Int, _ second: Int) throws {
    let (one, two) = (Self.ways[first], Self.ways[second])
    let lived = try Self.setUp(8, 6, 40)
    let tapped = lived.now
    lived.phone.refuses = { $0.name.hasPrefix("wayout.") }
    _ = try Self.bareWayOut(lived).open(at: lived.now, in: lived.calendar, one)
    lived.now += 40
    lived.phone.ticks?.seconds += 40
    _ = try Self.bareWayOut(lived).open(at: lived.now, in: lived.calendar, two)
    lived.now += 10
    lived.phone.ticks?.seconds += 10
    lived.ask(nil, .place)
    #expect(!lived.isShut)
    // Help lasts an hour, and "I'm up" is for the rest of the morning. Both are past 6:55.
    #expect(Self.use(lived, to: tapped + 900) == nil)
    let isLong = first > 0 || second > 0
    #expect(lived.isShut != isLong, "\(one), then \(two)")
    #expect(Self.use(lived, to: try lived.date(8, 12)) == nil)
    #expect(!lived.isShut)
  }

  /// iPhone takes none of the timers the look would lock them again with.
  @Test(arguments: 0..<2) func noTimerToLockAgain(_ way: Int) throws {
    let lived = try Self.setUp()
    let way = Self.ways[way]
    lived.phone.refuses = { $0.name.hasPrefix("wayout.") || $0.name.hasPrefix("relock.") }
    _ = try Self.bareWayOut(lived).open(at: lived.now, in: lived.calendar, way)
    lived.now += 30
    lived.phone.ticks?.seconds += 30
    lived.ask(nil, .app)
    #expect(!lived.isShut)
    lived.now += 60
    lived.phone.ticks?.seconds += 60
    lived.ask(nil, .place)
    #expect(!lived.isShut)
  }

  /// The disk was stuck while they were let out, and the file is written minutes later, when that way out
  /// is long known and they've locked their apps again.
  @Test(arguments: 0..<3) func writtenLate(_ way: Int) throws {
    let lived = try Self.setUp()
    let way = Self.ways[way]
    let phone = try Self.iPhone(lived)
    let late = LockBook.timers(after: way, tappedAt: lived.now, in: lived.calendar).1.first?.name
    _ = BareWayOut(phone).open(at: lived.now, in: lived.calendar, way)
    lived.now += 20
    lived.phone.ticks?.seconds += 20
    lived.ask(nil)
    #expect(!lived.isShut)
    lived.now += 40
    lived.phone.ticks?.seconds += 40
    lived.ask(.lockAgain)
    #expect(lived.isShut)
    phone.files[LockFiles.out] = late.map { Data($0.utf8) }
    lived.now += 30
    lived.phone.ticks?.seconds += 30
    lived.ask(nil, .place)
    #expect(lived.isShut)
    #expect(Self.use(lived, to: try lived.date(8, 12)) == nil)
  }
}
