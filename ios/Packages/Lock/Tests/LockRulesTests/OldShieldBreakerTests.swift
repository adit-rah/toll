import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// The lock before this one left a shield up, and this one's is up too. Somebody is let out, and the app is ended
/// at any call or iPhone never answers one. They're out within a few minutes, and locked again after it.
struct OldShieldBreakerTests {
  static let ways: [LockCommand] = [.unlock(.urgent), .unlockForHelp, .imUp]
  static let old = ["block.0", "sleep", "blocks"]

  static func night(_ way: LockCommand) throws -> Lived {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: way == .imUp ? try lived.date(8, 6, 30) : try lived.date(8, 1))
    return lived
  }

  @Test(arguments: ways, [nil, "block.0", "blocks"] as [String?]) func endedAtAnyCall(
    _ way: LockCommand, old: String?
  ) throws {
    let before = try Self.night(way)
    var (mine, theirs, relock): ([Int], [Int], [String]) = ([], [], [])
    var tried = 0
    for left in 0..<90 {
      let lived = Lived(copying: before)
      let phone = try #require(lived.phone as? MadeUpIPhone)
      phone.now = lived.now
      if let old { phone.shields[old] = AppChoice(data: Data([9]), count: 1) }
      phone.steps = left
      nonisolated(unsafe) let disk = phone
      _ = BareWayOut(phone, disk: { disk }).open(at: lived.now, in: lived.calendar, way)
      let isOver = phone.isAlive()
      phone.steps = nil
      let isKnown = phone.files[LockFiles.out] != nil
      let tap = lived.now
      lived.use(to: tap + 150)
      if isKnown {
        tried += 1
        if phone.shields.keys.contains(where: { $0.hasPrefix("lock") }) { mine.append(left) }
        if phone.oldShut { theirs.append(left) }
      }
      lived.use(to: tap + (way == .unlockForHelp ? 3720 : 420))
      let isShut = phone.shields.keys.contains { $0.hasPrefix("lock") }
      if isKnown, isShut != (way != .imUp) {
        relock.append("\(left): \(isShut ? "locked" : "open")")
      }
      if phone.oldShut, isKnown {
        lived.use(to: tap + 86_400)
        let isStill = phone.oldShut
        lived.send(.unlock(.urgent))
        if isStill || phone.oldShut {
          relock.append("\(left): old one up a day later, after another tap \(phone.oldShut)")
        }
      }
      if isOver { break }
    }
    #expect(tried > 0)
    #expect(mine.isEmpty, "this lock's is still up, ended after \(mine)")
    #expect(theirs.isEmpty, "the old one's is still up, ended after \(theirs)")
    #expect(relock.isEmpty, "\(relock.count): \(relock.prefix(8))")
  }

  /// The earlier lock's timers are still there, or this one has no book yet. Then a look finds it by itself.
  @Test(arguments: ways, [true, false]) func withItsTimersOrWithoutABook(
    _ way: LockCommand, hasBook: Bool
  ) throws {
    let before = try Self.night(way)
    var stays: [Int] = []
    for left in 0..<90 {
      let lived = Lived(copying: before)
      let phone = try #require(lived.phone as? MadeUpIPhone)
      phone.now = lived.now
      phone.shields["blocks"] = AppChoice(data: Data([9]), count: 1)
      if hasBook {
        let hours = LockTimer(name: "door", hours: .daily(from: .init(20), to: .init(21)))
        #expect(phone.start("door", TimerHours(hours, in: lived.calendar)))
      } else {
        phone.saved = .earlier
        phone.shields["lock"] = nil
      }
      phone.steps = left
      nonisolated(unsafe) let disk = phone
      _ = BareWayOut(phone, disk: { disk }).open(at: lived.now, in: lived.calendar, way)
      let isOver = phone.isAlive()
      phone.steps = nil
      if phone.files[LockFiles.out] != nil
        || !phone.timers.keys.filter({ $0.hasPrefix("soon") }).isEmpty
      {
        lived.use(to: lived.now + 150)
        if phone.oldShut { stays.append(left) }
      }
      if isOver { break }
    }
    #expect(stays.isEmpty, "the old one's is still up, ended after \(stays)")
  }

  /// iPhone never answers one call to open a shield, and the app hangs there for good. The monitor goes on.
  @Test(arguments: ways, [0, 1, 2, 19, 20, 29]) func aCallThatNeverEnds(
    _ way: LockCommand, _ call: Int
  )
    async throws
  {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    let turn = OneAtATime()
    let monitor = phone.program(turn, isApp: false)
    let start = phone.goes(to: day + (way == .imUp ? 16.5 : 9.7) * 3600)
    await monitor.ask(nil, .place, at: start)
    phone.within { $0.shields["blocks"] = AppChoice(data: Data([9]), count: 1) }
    let gate = Gate()
    defer { gate.open() }
    phone.hangsOnce(.open, skips: call, gate)
    let out = Task {
      await onAThread { _ = BareWayOut(phone, disk: { phone }).open(at: start, in: .current, way) }
    }
    #expect(await gate.isReached())
    func own() -> Bool { phone.within { $0.shields.keys.contains { $0.hasPrefix("lock") } } }
    let atOnce = own()
    func use(_ minutes: Int) async {
      for _ in 0..<minutes {
        let now = phone.goes(to: phone.within { $0.now } + 60)
        for call in phone.within({ $0.calls(at: now) }) { await monitor.ask(nil, call, at: now) }
      }
    }
    await use(2)
    let (after, old) = (own(), phone.within { $0.oldShut })
    await use(way == .unlockForHelp ? 60 : 5)
    let again = own()
    print(
      "HANG \(way) \(call): own at once \(atOnce), after 2 min \(after), old \(old), later \(again)"
    )
    #expect(!after)
    #expect(atOnce == (call == 0))
    #expect(again == (way != .imUp))
    gate.open()
    await out.value
  }
}
