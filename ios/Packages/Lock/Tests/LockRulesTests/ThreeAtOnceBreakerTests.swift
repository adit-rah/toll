import Foundation
import Promises
import StandIns
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// Three programs are at the lock at once: their calls come in an order made up by a number, some of them are
/// ended by iPhone on the way, and one may sleep for minutes or hours in the middle of a call.
struct ThreeAtOnceBreakerTests {
  typealias Two = TwoAtOnceBreakerTests
  private static func number(_ name: String) -> Int? {
    ProcessInfo.processInfo.environment[name].flatMap { Int($0) }
  }
  #if canImport(Darwin)
    static let count = number("LIVES") ?? 700
  #else
    static let count = number("LIVES") ?? 40
  #endif
  static let from = UInt64(number("FROM") ?? 0)

  private static func commands(at now: Date) -> [LockCommand?] {
    [
      nil, nil, nil, nil, .unlock(.urgent), .unlock(.fiveMinutes), .unlockForHelp, .lockAgain,
      .keepLocked, .undo(from: .app), .endEarlyLock, .imUp, .lockNow(from: .app), .skipTonight,
      .setUsual(Two.hours), .useUsualTonight, .pause(.away, until: now + 7200), .resume,
      .refresh(AppChoice(data: Data([2]), count: 3)), .skipDaytimeToday(Two.id),
    ]
  }
  private static func start(_ at: AtTheLock, on phone: MadeUpIPhone, isApp: Bool) -> Lane {
    let (lane, calendar, asked) = (Lane(), phone.calendar, phone.now)
    let via = Via(phone, lane)
    lane.run {
      _ = LookTurn.take(at.command, at.wake, alone: via.alone) {
        var known = PhoneLock.Known()
        (known.access, known.phone) = (isApp ? .allowed : nil, "this phone")
        known.ticks = via.phone.ticks
        return PhoneLock(via, via, in: calendar, known, clock: { via.phone.now })
      } now: { _ in
        via.phone.now
      } _: { lock, now, wake, command in
        LockRun(lock, in: calendar, opensStrays: false, asked: asked)
          .wake(wake, command, id: UUID(), at: now)
      }
    }
    return lane
  }
  private static func pass(_ lived: Lived, _ phone: MadeUpIPhone, _ seconds: TimeInterval) {
    lived.now += seconds
    phone.now = lived.now
    phone.ticks?.seconds += seconds
  }
  /// Only iPhone's calls wake the lock, one after the other.
  private static func hear(_ lived: Lived, _ phone: MadeUpIPhone) {
    for _ in 0..<10 {
      let calls = phone.calls(at: lived.now)
      if calls.isEmpty { return }
      for wake in calls { start(.init(wake), on: phone, isApp: false).goOn() }
    }
  }

  /// What's wrong for longer than 20 minutes after the last of them, or at the end. A call for help that was
  /// ended after apps opened, and before that was written down, has only its timer, an hour later.
  static func life(_ seed: UInt64, sleeps: Bool, ends: Bool) throws -> String? {
    var dice = Dice(seed: seed)
    let moment = Two.Moment.allCases.randomElement(using: &dice) ?? .night
    let base = try Two.lived(moment)
    base.phone.ticks = Ticks(boot: "0", seconds: 1e6)
    base.ask(nil)
    let lived = Lived(copying: base)
    guard let phone = lived.phone as? MadeUpIPhone else { return "no iPhone" }
    phone.now = lived.now
    var story = ["\(moment)"]
    var lanes: [Lane] = []
    var gone: [Lane] = []
    var isForHelp = false
    for index in 0..<3 {
      let command = commands(at: lived.now).randomElement(using: &dice) ?? nil
      isForHelp = isForHelp || command == .unlockForHelp
      let at = AtTheLock(index == 0 ? .app : .tap, command)
      lanes.append(start(at, on: phone, isApp: index == 0))
      story.append("\(index): \(at)")
      let calls = Int.random(in: 0..<45, using: &dice)
      lanes[index].goOn(calls)
      story.append("\(index) goes on \(calls)")
    }
    var hasSlept = false
    for _ in 0..<12 where !lanes.isEmpty {
      let index = Int.random(in: 0..<lanes.count, using: &dice)
      switch Int.random(in: 0..<10, using: &dice) {
      case 0 where ends && gone.count < 2:
        gone.append(lanes.remove(at: index))
        story.append("\(index) ends")
      case 1 where sleeps && !hasSlept:
        hasSlept = true
        let times: [TimeInterval] = [20, 70, 330, 1500, 9000, 27_000]
        let time = times.randomElement(using: &dice) ?? 20
        story.append("\(Int(time)) s")
        let end = lived.now + time
        while lived.now < end {
          pass(lived, phone, min(60, end.timeIntervalSince(lived.now)))
          hear(lived, phone)
        }
      default:
        let calls = [1, 2, 3, 5, 9, 20].randomElement(using: &dice) ?? 1
        lanes[index].goOn(calls)
        story.append("\(index) goes on \(calls)")
      }
      lanes.removeAll { $0.isOver }
    }
    for lane in lanes { lane.goOn() }
    let copy = Lived(copying: lived)
    for lane in gone { lane.goOn() }
    guard let phone = copy.phone as? MadeUpIPhone else { return "no iPhone" }
    let start = copy.now
    phone.now = start
    // How long it stays wrong is worth knowing too, and what's there to put it right.
    var wrong: (first: String, last: TimeInterval)?
    if gone.isEmpty, let broken = copy.broken() {
      wrong = ("at once \(broken), with \(phone.timers.keys.sorted())", 0)
    }
    let most: TimeInterval = gone.isEmpty ? 0 : isForHelp ? 3600 : 1260
    let end = max(try copy.date(8, 9, 30), start + 4800)
    while copy.now < end {
      pass(copy, phone, copy.now < start + 3900 ? 60 : 600)
      hear(copy, phone)
      let after = copy.now.timeIntervalSince(start)
      if after > most, let broken = copy.broken() {
        wrong = (wrong?.first ?? "\(Int(after)) s later \(broken)", after)
      }
    }
    return wrong.map {
      "\(seed): \($0.first), and until \(Int($0.last)) s: \(story.joined(separator: ", "))"
    }
  }

  @Test(arguments: [false, true], [false, true]) func lives(sleeps: Bool, ends: Bool) throws {
    var wrong: [String] = []
    for seed in 0..<UInt64(Self.count) {
      if let what = try Self.life(Self.from + seed, sleeps: sleeps, ends: ends) {
        wrong.append(what)
      }
    }
    #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(4).joined(separator: "\n"))")
  }

  /// iPhone puts the app to sleep in the middle of a look at night. Hours after the unlock time it goes on for
  /// a few calls, and is ended. The one that shuts apps may be the first of them.
  @Test(arguments: [Two.Moment.relocking, .night], [3000.0, 27_600])
  func endedAsItWakes(_ moment: Two.Moment, sleeps: TimeInterval) throws {
    let base = try Two.lived(moment)
    base.phone.ticks = Ticks(boot: "0", seconds: 1e6)
    var wrong: [String] = []
    outer: for calls in 0..<80 {
      for more in [1, 3] {
        let lived = Lived(copying: base)
        guard let phone = lived.phone as? MadeUpIPhone else { return }
        phone.now = lived.now
        let lane = Self.start(.init(.app), on: phone, isApp: true)
        lane.goOn(calls)
        if lane.isOver { break outer }
        let end = lived.now + sleeps
        while lived.now < end {
          Self.pass(lived, phone, 60)
          Self.hear(lived, phone)
        }
        lane.goOn(more)
        let copy = Lived(copying: lived)
        lane.goOn()
        guard let phone = copy.phone as? MadeUpIPhone else { return }
        let start = copy.now
        var last: (TimeInterval, String)?
        while copy.now < start + 5 * 3600 {
          Self.pass(copy, phone, copy.now < start + 1800 ? 60 : 600)
          Self.hear(copy, phone)
          let after = copy.now.timeIntervalSince(start)
          if after > 1260, let broken = copy.broken() { last = (after, broken) }
        }
        if let last { wrong.append("\(calls)+\(more): \(Int(last.0)) s later \(last.1)") }
      }
    }
    #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(6).joined(separator: "\n"))")
  }
}
