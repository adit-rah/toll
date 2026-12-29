import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// Two looks at once, both in their first 3 seconds, when neither asks whether anyone went past. That's
/// how it is when the one that was slow goes on just after the other went past it, and when a third
/// waited behind both.
struct TwoAtOnceBreakerTests {
  /// Until this moment the phone was in use, and everything went as it should.
  enum Moment: CaseIterable {
    case night, locking, unlocking, relocking, dayStarts, dayEnds, early, before, opening
  }
  static let id = UUID()
  /// One in five of all the ways the two can go. `EVERY=1` for all of them.
  static let every = ProcessInfo.processInfo.environment["EVERY"].flatMap { Int($0) } ?? 5

  static func lived(_ moment: Moment) throws -> Lived {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.ask(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.ask(
      .saveDaytime(
        DaytimeLock(
          id: id, name: "", weekdays: Set(1...7), from: .init(16), to: .init(17))))
    switch moment {
    case .night: lived.use(to: try lived.date(7, 23, 40))
    case .locking:
      lived.use(to: try lived.date(7, 23, 9))
      lived.now += 60
    case .unlocking:
      lived.use(to: try lived.date(8, 6, 59))
      lived.now += 60
    case .relocking:
      lived.use(to: try lived.date(7, 23, 40))
      lived.ask(.unlock(.urgent), .tap)
      lived.now += 300
    case .opening:
      lived.use(to: try lived.date(7, 23, 40))
      lived.ask(.unlock(.fiveMinutes), .tap)
      lived.now += 60
    case .dayStarts:
      lived.use(to: try lived.date(7, 15, 59))
      lived.now += 60
    case .dayEnds:
      lived.use(to: try lived.date(7, 16, 59))
      lived.now += 60
    case .early:
      lived.use(to: try lived.date(7, 21))
      lived.ask(.lockNow(from: .app))
      lived.now += 60
    case .before: lived.use(to: try lived.date(7, 21))
    }
    return lived
  }

  struct Pair: Sendable, CustomStringConvertible {
    var moment: Moment
    var one: AtTheLock
    var other: AtTheLock
    var description: String { "\(moment): \(one) and \(other)" }
  }
  static let night = "night.2310-0700"
  static let hours = UsualHours(every: .init(lock: .init(22, 30), unlock: .init(6, 30)))
  static let looks: [Pair] = [
    Pair(moment: .night, one: .init(.app), other: .init(.tap)),
    Pair(moment: .locking, one: .init(.app), other: .init(.timer(night, isStart: true))),
    Pair(moment: .unlocking, one: .init(.app), other: .init(.timer(night, isStart: false))),
    Pair(moment: .relocking, one: .init(.app), other: .init(.tap)),
    Pair(
      moment: .dayStarts, one: .init(.app), other: .init(.timer("day.1600-1700", isStart: true))),
    Pair(moment: .dayEnds, one: .init(.app), other: .init(.timer("day.1600-1700", isStart: false))),
    Pair(moment: .early, one: .init(.app), other: .init(.tap)),
    Pair(moment: .opening, one: .init(.app), other: .init(.tap)),
  ]
  static let asks: [Pair] = [
    Pair(moment: .night, one: .init(.app), other: .init(.tap, .unlock(.urgent))),
    Pair(moment: .night, one: .init(.app), other: .init(.tap, .unlock(.fiveMinutes))),
    Pair(moment: .night, one: .init(.tap), other: .init(.app, .unlockForHelp)),
    Pair(moment: .early, one: .init(.app), other: .init(.tap, .endEarlyLock)),
    Pair(moment: .early, one: .init(.app), other: .init(.tap, .undo(from: .app))),
    Pair(moment: .before, one: .init(.tap), other: .init(.app, .lockNow(from: .app))),
    Pair(moment: .before, one: .init(.tap), other: .init(.app, .setUsual(hours))),
    Pair(moment: .before, one: .init(.tap), other: .init(.app, .skipTonight)),
    Pair(moment: .relocking, one: .init(.app), other: .init(.tap, .unlock(.urgent))),
    Pair(moment: .unlocking, one: .init(.app), other: .init(.tap, .unlock(.urgent))),
    Pair(moment: .night, one: .init(.tap), other: .init(.app, .deleteEverything)),
  ]

  /// `first` makes some calls, `second` makes some, and then each goes on to its end.
  static func both(
    _ lived: Lived, _ first: AtTheLock, _ calls: Int, _ second: AtTheLock, _ more: Int,
    firstEndsFirst: Bool
  ) -> (one: LockAnswer?, other: LockAnswer?, left: (Bool, Bool)) {
    guard let phone = lived.phone as? MadeUpIPhone else { return (nil, nil, (false, false)) }
    let calendar = lived.calendar
    let now = lived.now
    phone.now = now
    let answers = Mutex<[Int: LockAnswer]>([:])
    func start(_ at: AtTheLock, _ index: Int) -> Lane {
      let lane = Lane()
      let via = Via(phone, lane)
      lane.run {
        var known = PhoneLock.Known()
        known.access = .allowed
        known.phone = "this phone"
        known.isLast = at.command == .deleteEverything
        let lock = PhoneLock(via, via, in: calendar, known, clock: { now })
        let result = LockRun(lock, in: calendar, opensStrays: false)
          .wake(at.wake, at.command, id: UUID(), at: now)
        answers.withLock { $0[index] = result?.answer }
      }
      return lane
    }
    let one = start(first, 0)
    one.goOn(calls)
    let isMidway = !one.isOver
    let two = start(second, 1)
    two.goOn(more)
    let isMidwayToo = !two.isOver
    if firstEndsFirst { one.goOn() }
    two.goOn()
    one.goOn()
    return answers.withLock { ($0[0], $0[1], (isMidway, isMidwayToo)) }
  }

  private static func left(_ lived: Lived) -> String {
    let file = lived.phone.data.map { String(decoding: $0, as: UTF8.self) } ?? ""
    let ids = try? Regex("[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}")
    let plain = ids.map { file.replacing($0, with: "") } ?? file
    let timers = lived.phone.timers.map { "\($0.key) \($0.value.began as Any)" }.sorted()
    return "\(lived.phone.shut.count) \(timers) \(plain)"
  }

  /// From there only iPhone's timers wake the lock, with the phone in use. Nil when all is as it should be.
  static func after(_ lived: Lived) throws -> String? {
    let start = lived.now
    let morning = try lived.date(8, 7, 2)
    let (dusk, dawn) = (try lived.date(7, 23, 12), try lived.date(8, 6, 29))
    var openSince: Date?
    while lived.now < max(morning, start + 120) {
      lived.now += 60
      lived.hear()
      let isNight = lived.now > dusk && lived.now < dawn
      if isNight, !lived.isShut {
        openSince = openSince ?? lived.now
        if let openSince, lived.now.timeIntervalSince(openSince) > 3660,
          lived.book.tonight?.isSkipped != true, lived.book.isSetUp
        {
          return "open for an hour at night"
        }
      } else {
        openSince = nil
      }
    }
    return lived.isShut ? "locked after the unlock time" : nil
  }

  private func judge(_ pair: Pair) throws {
    var wrong: [String: (count: Int, first: String)] = [:]
    var tried = 0
    let base = try Self.lived(pair.moment)
    // Most ways to go end in a state that was lived on from already.
    var known: [String: String?] = [:]
    for (first, second) in [(pair.one, pair.other), (pair.other, pair.one)] {
      outer: for calls in 1..<80 {
        for more in stride(from: 1 + calls % Self.every, to: 80, by: Self.every) {
          let ends = more / Self.every % 2 == 0
          let lived = Lived(copying: base)
          let result = Self.both(lived, first, calls, second, more, firstEndsFirst: ends)
          if !result.left.0 { break outer }
          tried += 1
          let at = "\(first) stops after \(calls), the other after \(more)"
          func add(_ what: String) {
            wrong[what] = ((wrong[what]?.count ?? 0) + 1, wrong[what]?.first ?? at)
          }
          let answer =
            pair.other.command == nil
            ? nil : (first.command == nil ? result.other : result.one)
          if let command = pair.other.command, command.isWayOut, let answer, answer.refusal == nil,
            lived.isShut
          {
            add("the way out was undone at once")
          }
          let used = lived.book.counted.count
          if pair.moment == .opening, used != 1 { add("later: \(used) uses counted") }
          let mayBe = lived.broken().map { $0.prefix(while: { !$0.isNumber }) }
          if let mayBe { add("at once: \(mayBe)") }
          let left = Self.left(lived)
          if known[left] == nil { known.updateValue(try Self.after(lived), forKey: left) }
          if case .some(.some(let later)) = known[left] { add("later: \(later)") }
          if !result.left.1 { break }
        }
      }
    }
    let bad = wrong.filter { $0.key.hasPrefix("later") || $0.key.hasPrefix("the way out") }
    #expect(bad.isEmpty, "\(pair), of \(tried) ways: \(bad)")
  }

  @Test(arguments: looks) func twoLooks(pair: Pair) throws { try judge(pair) }
  @Test(arguments: asks) func aLookAndACommand(pair: Pair) throws { try judge(pair) }

  // MARK: Past the 3 seconds

  /// A look that's been at it for over 3 seconds, stopped before each of its calls. Another goes past
  /// and ends, and the first goes on, and looks afresh when it finds out.
  struct Passed: Sendable, CustomStringConvertible {
    var moment: Moment
    var stuck: AtTheLock
    var other: AtTheLock
    /// How much later the other comes.
    var wait: TimeInterval
    var description: String { "\(moment): \(stuck), passed by \(other)" }
  }
  static let passed: [Passed] = [
    Passed(moment: .night, stuck: .init(.app), other: .init(.tap, .unlock(.urgent)), wait: 60),
    Passed(
      moment: .night, stuck: .init(.app, .unlock(.urgent)), other: .init(.tap), wait: 3),
    Passed(
      moment: .night, stuck: .init(.app, .unlock(.fiveMinutes)), other: .init(.tap), wait: 3),
    Passed(
      moment: .night, stuck: .init(.app), other: .init(.timer(night, isStart: false)),
      wait: 7 * 3600 + 1200),
    Passed(
      moment: .early, stuck: .init(.app, .undo(from: .app)), other: .init(.tap), wait: 3),
    Passed(
      moment: .before, stuck: .init(.app, .setUsual(hours)),
      other: .init(.timer(night, isStart: true)), wait: 7800),
    Passed(
      moment: .before, stuck: .init(.app, .lockNow(from: .app)), other: .init(.tap), wait: 3),
    Passed(
      moment: .dayEnds, stuck: .init(.app), other: .init(.timer("day.1600-1700", isStart: false)),
      wait: 3),
  ]

  private final class Stopped: @unchecked Sendable {  // One lane at a time.
    let lived: Lived
    let lane = Lane()
    let calls: Int
    var answer: LockAnswer?
    var wasPassed = false
    init(_ lived: Lived, _ calls: Int) { (self.lived, self.calls) = (lived, calls) }
    func begin(_ at: AtTheLock) {
      let (calendar, now) = (lived.calendar, lived.now)
      lived.phone.now = now
      lane.run { [self] in
        func look(_ wake: LockWake, _ command: LockCommand?) -> PhoneLock? {
          guard let phone = lived.phone as? MadeUpIPhone else { return nil }
          let via = Via(phone, lane)
          var known = PhoneLock.Known()
          (known.access, known.phone) = (.allowed, "this phone")
          let lock = PhoneLock(via, via, in: calendar, known, clock: { via.phone.now })
          let time = command == nil && wake == .tap ? phone.now : now
          let result = LockRun(lock, in: calendar).wake(wake, command, id: UUID(), at: time)
          if command != nil { answer = result?.answer }
          return lock
        }
        if look(at.wake, at.command)?.turn.wasPassed == true {
          wasPassed = true
          _ = look(.tap, nil)
        }
      }
      lane.goOn(calls)
    }
  }

  @Test(arguments: passed) func passedAtEachStep(pair: Passed) async throws {
    let base = try Self.lived(pair.moment)
    var all: [(Stopped, more: Int)] = []
    for calls in 0..<70 {
      let first = Stopped(Lived(copying: base), calls)
      first.begin(pair.stuck)
      if first.lane.isOver { break }
      all.append((first, 0))
      for more in 1...3 {
        let next = Stopped(Lived(copying: base), calls)
        next.begin(pair.stuck)
        all.append((next, more))
      }
    }
    try await Task.sleep(for: .seconds(LockNumbers.turn + 0.1))
    var wrong: [String: [String]] = [:]
    for (one, more) in all {
      one.lane.goOn(more)
      let lived = one.lived
      lived.now += pair.wait
      let other = lived.ask(pair.other.command, pair.other.wake)
      lived.phone.now = lived.now
      one.lane.goOn()
      func add(_ what: String) { wrong[what, default: []].append("\(one.calls)+\(more)") }
      if pair.other.command?.isWayOut == true, other?.refusal == nil, lived.isShut {
        add("the way out was undone")
      }
      if let broken = lived.broken() {
        add("at once: \(broken.prefix(while: { !$0.isNumber }))")
      }
      if pair.moment != .dayEnds, let later = try Self.after(lived) { add("later: \(later)") }
    }
    #expect(wrong.isEmpty, "\(pair), of \(all.count) ways: \(wrong)")
  }
}
