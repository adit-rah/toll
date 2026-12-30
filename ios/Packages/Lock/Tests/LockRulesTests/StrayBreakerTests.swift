import Foundation
import Promises
import StandIns
import Testing

@testable import LockDevice
@testable import LockRules

/// Up to four locks at once on a phone with real shields, and programs that are stopped anywhere. The app
/// is open all along, so only its first look opens shields nobody wrote down.
struct StrayBreakerTests {
  static let ids = (0..<3).map { _ in UUID() }

  /// Someone's few days, on the minute.
  private struct Days {
    let lived = Lived(onIPhone: true)
    var dice: Dice
    var story: [String] = []
    var boots = 0
    var realSeconds = 0.0
    let isBad: Bool

    init(_ number: Int) throws {
      dice = Dice(seed: UInt64(number) &* 7919 &+ 11)
      isBad = number % 2 == 1
      try lived.go(7, 14)
      lived.phone.ticks = Ticks(boot: "0", seconds: 0)
      lived.begin()
      lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
      lived.ask(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
      for index in 0..<3 {
        lived.ask(.saveDaytime(daytime(index)))
        lived.ask(.choose(AppChoice(data: Data([UInt8(10 + index)]), count: 1), for: ids[index]))
      }
    }

    mutating func chance(_ percent: Int) -> Bool {
      Int.random(in: 0..<100, using: &dice) < percent
    }
    mutating func daytime(_ index: Int) -> DaytimeLock {
      let from = TimeOfDay(minutes: 15 * Int.random(in: 0..<96, using: &dice))
      return DaytimeLock(
        id: ids[index], name: "", weekdays: Set(1...7), from: from,
        to: from.adding(15 * Int.random(in: 1...20, using: &dice)))
    }

    /// Nil when nothing is wrong after a look that ended.
    mutating func look(_ command: LockCommand?, _ wake: LockWake) -> String? {
      lived.phone.steps = chance(20) ? Int.random(in: 0..<14, using: &dice) : nil
      let run = LockRun(
        lived.phone, in: lived.calendar, opensStrays: false, answersFirst: wake == .app)
      let result = run.wake(wake, command, id: lived.newID(), at: lived.now)
      let wasStopped = lived.phone.steps.map { $0 < 0 } ?? false
      lived.phone.steps = nil
      story.append(
        "\(lived.now.ISO8601Format()) \(wake) \(command.map { "\($0)".prefix(70) } ?? "")"
          + " -> \((lived.phone as? MadeUpIPhone)?.shields.keys.sorted() ?? [])"
          + (wasStopped ? " STOPPED" : ""))
      if wasStopped { return nil }
      if let wrong = lived.broken() { return wrong }
      // Half the time the app ends right after its answer.
      if result?.isUnfinished == true, chance(50) { return look(nil, .app) }
      return nil
    }

    mutating func live(_ minutes: Int) -> String? {
      for _ in 0..<minutes {
        lived.now += 60
        realSeconds += 60
        lived.phone.ticks?.seconds += 60
        if isBad, chance(1) {
          let hour = realSeconds
          let bad = Int.random(in: 0..<30, using: &dice)
          lived.phone.refuses = { timer in
            var dice = Dice(seed: timer.name.utf8.reduce(UInt64(hour)) { $0 &* 31 &+ UInt64($1) })
            return Int.random(in: 0..<100, using: &dice) < bad
          }
        }
        if isBad, chance(1) { lived.phone.canWrite.toggle() }
        if !lived.phone.canWrite, chance(10) { lived.phone.canWrite = true }
        if chance(100), Int.random(in: 0..<2000, using: &dice) == 0 {
          boots += 1
          lived.phone.ticks = Ticks(boot: "\(boots)", seconds: 0)
          story.append("restarts")
        }
        for call in lived.phone.calls(at: lived.now) {
          if let wrong = look(nil, call) { return wrong }
        }
        if chance(3), let wrong = press() { return wrong }
      }
      return nil
    }

    private mutating func press() -> String? {
      let index = Int.random(in: 0..<3, using: &dice)
      let asks: [LockCommand?] = [
        nil, nil, .lockNow(from: .app), .undo(from: .app), .unlock(.urgent), .unlock(.fiveMinutes),
        .unlockForHelp, .lockAgain, .imUp, .endEarlyLock, .saveDaytime(daytime(index)),
        .deleteDaytime(ids[index]), .skipDaytimeToday(ids[index]), .skipTonight, .useUsualTonight,
        .pause(.chosen, until: lived.now + 90_000), .resume, .setRules(NightRules()),
        .choose(AppChoice(data: Data([2]), count: 2)),
        .choose(AppChoice(data: Data([3]), count: 2), for: ids[index]),
      ]
      return look(asks.randomElement(using: &dice) ?? nil, chance(70) ? .app : .tap)
    }
  }

  private static let days =
    ProcessInfo.processInfo.environment["STRAYS"].flatMap { Int($0) } ?? 40

  @Test(arguments: 0..<4) func whatIsShutIsWhatTheFileSays(group: Int) throws {
    for number in stride(from: group, to: Self.days, by: 4) {
      var life = try Days(number)
      if let wrong = life.live(3 * 1440) {
        Issue.record("\(number): \(wrong)\n\(life.story.suffix(12).joined(separator: "\n"))")
      }
    }
  }

  /// Three locks are on, some end, and the program is stopped after any step of that. The next look is
  /// one that knows of no reason to open more than the file says.
  @Test(arguments: [LockWake.app, .place, .tap, .timer("night.2310-0700", isStart: false)])
  func stoppedAsSomeEnd(next: LockWake) throws {
    for (minute, left) in [(0, 2), (30, 1)] {
      for steps in 0..<30 {
        let lived = try Lived.onTheIPhone()
        for index in 0..<2 {
          let id = Self.ids[index]
          lived.ask(
            .saveDaytime(
              DaytimeLock(
                id: id, name: "", weekdays: Set(1...7), from: .init(22, 15 + index),
                to: .init(0, 30 * index))))
          lived.ask(.choose(AppChoice(data: Data([UInt8(10 + index)]), count: 1), for: id))
        }
        lived.use(to: try lived.date(7, 23, 50))
        #expect(lived.phone.shut.count == 3)
        lived.skip(to: try lived.date(8, 0, minute))
        lived.phone.steps = steps
        lived.run.wake(.tap, .setRules(NightRules()), id: UUID(), at: lived.now)
        let wasStopped = lived.phone.steps.map { $0 < 0 } ?? false
        lived.phone.steps = nil
        LockRun(lived.phone, in: lived.calendar, opensStrays: false)
          .wake(next, id: UUID(), at: lived.now + 1)
        #expect(lived.phone.shut.count == left && lived.broken() == nil, "\(steps) steps")
        if !wasStopped { break }
      }
    }
  }
}

extension Lived {
  /// 11:10 pm to 7:00 am, on a phone with real shields.
  fileprivate static func onTheIPhone() throws -> Lived {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.ask(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    return lived
  }
}
