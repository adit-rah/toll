import Foundation
import Promises
import StandIns
import Testing

@testable import LockDevice
@testable import LockRules

/// The app is stopped after any step of a change that lasts, and nobody opens it again. Only the timers
/// iPhone has are left to lock at night and to open in the morning.
struct EndedAfterAnswerBreakerTests {
  /// Where the change is made from.
  enum Before: CaseIterable { case setUp, firstTimes, twoKinds, full }

  private static func lived(_ before: Before) throws -> Lived {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.phone.ticks = Ticks(boot: "0", seconds: 0)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    if before == .firstTimes { return lived }
    lived.ask(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    if before == .setUp { return lived }
    lived.ask(
      .setUsual(
        UsualHours(
          weeknights: .init(lock: .init(23, 10), unlock: .init(7)),
          weekend: .init(lock: .init(0, 20), unlock: .init(9)))))
    if before == .twoKinds { return lived }
    for index in 0..<3 {
      lived.ask(
        .saveDaytime(
          DaytimeLock(
            id: UUID(), name: "", weekdays: Set(1...7), from: .init(16 + index),
            to: .init(16 + index, 45))))
    }
    // Others this version doesn't know take what's left.
    for index in lived.phone.timers.count..<20 {
      let hours = LockTimer.Hours.daily(from: .init(3, index), to: .init(4, index))
      _ = (lived.phone as FakePhone).start(LockTimer(name: "other.\(index)", hours: hours))
    }
    return lived
  }

  /// On the minute. What's true is looked at every 5, and at the lock and unlock times.
  private static func live(_ lived: Lived, _ hours: Int, zone: String?) -> String? {
    if let zone { lived.calendar.timeZone = TimeZone(identifier: zone) ?? .gmt }
    let end = lived.now + Double(hours) * 3600
    while lived.now < end {
      lived.now += 60
      lived.phone.ticks?.seconds += 60
      lived.hear()
      if Int(lived.now.timeIntervalSince1970) / 60 % 5 != 0 { continue }
      if lived.book.usual == nil { continue }
      if let wrong = lived.broken() { return "\(wrong) at \(lived.now)" }
    }
    return nil
  }

  @Test(arguments: 0..<10, Before.allCases) func untilTheNextNoon(which: Int, before: Before) throws
  {
    var seen: Set<String> = []
    for steps in 0..<60 {
      let lived = try Self.lived(before)
      if which == 6 { lived.ask(try AnswerFirstTests.commands(lived)[5]) }
      if which == 9 { lived.ask(.pause(.chosen, until: nil)) }
      lived.phone.steps = steps
      lived.answersFirst = true
      lived.ask(try AnswerFirstTests.commands(lived)[which])
      let isUnfinished = lived.isUnfinished
      if isUnfinished { lived.ask(nil) }
      lived.answersFirst = false
      let wasStopped = lived.phone.steps.map { $0 < 0 } ?? false
      lived.phone.steps = nil
      // Most steps leave the phone as another did.
      let file = lived.phone.data.map { String(decoding: $0, as: UTF8.self) } ?? ""
      if !seen.insert("\(lived.phone.timers.keys.sorted()) \(file)").inserted {
        if wasStopped { continue } else { return }
      }
      let zone = seen.count % 3 == 2 ? "Asia/Tokyo" : nil
      if let wrong = Self.live(lived, 46, zone: zone) {
        Issue.record("\(which) \(before) stopped after \(steps): \(wrong)")
        return
      }
      if !wasStopped { return }
    }
    Issue.record("it never finished")
  }

  /// iPhone refuses one kind of timer after another, from the answer on or only after it.
  @Test(
    arguments: 0..<10,
    ["night.", "check.", "end.", "midday", "tonight.", "day.", "daycheck.", "relock.", ""])
  func refusedOneAtATime(which: Int, kind: String) throws {
    for isLate in [false, true] {
      let lived = try Self.lived(.setUp)
      if which == 6 { lived.ask(try AnswerFirstTests.commands(lived)[5]) }
      if which == 9 { lived.ask(.pause(.chosen, until: nil)) }
      if !isLate { lived.phone.refuses = { $0.name.hasPrefix(kind) } }
      lived.answersFirst = true
      lived.ask(try AnswerFirstTests.commands(lived)[which])
      lived.phone.refuses = { $0.name.hasPrefix(kind) }
      let isUnfinished = lived.isUnfinished
      if isUnfinished { lived.ask(nil) }
      lived.answersFirst = false
      if let wrong = Self.live(lived, 46, zone: nil) {
        Issue.record("\(which) without \(kind), late \(isLate): \(wrong)")
      }
    }
  }

  /// Access is turned off in Settings right after the answer and on again before the night.
  @Test(arguments: 0..<10, [false, true]) func accessGoesAndComesBack(which: Int, keepsTimers: Bool)
    throws
  {
    let lived = try Self.lived(.setUp)
    if which == 6 { lived.ask(try AnswerFirstTests.commands(lived)[5]) }
    if which == 9 { lived.ask(.pause(.chosen, until: nil)) }
    lived.answersFirst = true
    lived.ask(try AnswerFirstTests.commands(lived)[which])
    lived.answersFirst = false
    lived.phone.access = .off
    if !keepsTimers { lived.phone.timers = [:] }
    lived.now += 600
    lived.phone.access = .allowed
    lived.ask(nil)
    #expect(Self.live(lived, 46, zone: nil) == nil)
  }

  /// The clocks go back, and the next lock starts in the hour that comes twice.
  @Test(arguments: [0, 1, 2, 3]) func theHourThatComesTwice(day: Int) throws {
    let lived = Lived(onIPhone: true)
    lived.now = try lived.date(31 - day, 14, month: 10)
    lived.phone.ticks = Ticks(boot: "0", seconds: 0)
    lived.begin()
    lived.answersFirst = true
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    let hours = UsualHours(every: .init(lock: .init(1, 30), unlock: .init(8)))
    #expect(lived.ask(.setUsual(hours))?.refusal == nil)
    lived.answersFirst = false
    #expect(Self.live(lived, 24 * (day + 2), zone: nil) == nil)
    #expect(lived.book.nights.filter(\.locked).count >= day)
  }

  /// The very first times. The app ends right after its answer, and the phone is off all that night.
  @Test(arguments: [false, true]) func theFirstNightIsMissed(comesTwice: Bool) throws {
    let lived = Lived(onIPhone: true)
    lived.now = try lived.date(comesTwice ? 31 : 20, 14, month: 10)
    lived.phone.ticks = Ticks(boot: "0", seconds: 0)
    lived.begin()
    lived.answersFirst = true
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.ask(.setUsual(UsualHours(every: .init(lock: .init(1, 30), unlock: .init(8)))))
    lived.answersFirst = false
    lived.now += 24 * 3600
    lived.phone.ticks?.seconds += 24 * 3600
    #expect(Self.live(lived, 24, zone: nil) == nil)
    let hasLocked = lived.book.nights.contains { $0.locked }
    #expect(hasLocked || lived.isShut, "\(lived.phone.timers.keys.sorted())")
  }
}
