import Foundation
import Promises
import StandIns
import Testing

@testable import LockRules

/// Made-up people for 60 nights each. They pick the phone up at any hour, press anything, change their
/// minds, fly, set the clock and let their phone die, and every other phone loses calls, makes them
/// late or twice, refuses timers and stops the program halfway. After every look at the lock, what
/// must always hold is checked.
///
/// 60 people each time. `PEOPLE=1000` before a change to when apps lock is handed in.
struct LifeTests {
  static let environment = ProcessInfo.processInfo.environment
  static let people = environment["PEOPLE"].flatMap { Int($0) } ?? 60
  /// The long run lives a slice of them on each of its machines, from here to `PEOPLE` or `PHONES`.
  static let from = environment["LIVES_FROM"].flatMap { Int($0) } ?? 0
  static let nights = 60
  static let groups = 20
  /// Lives that once found a fault. They're lived every time, however many others are.
  static let keptPhones = [20, 165, 285, 585, 597, 789, 969]
  static let kept = [28, 49, 55, 85, 94, 182, 440, 605, 735, 736, 861, 903]

  /// How much must have locked is an average: under 5 lives of a slice, one quiet life decides it.
  private static func isEnough(_ lives: Int, _ floor: Bool) -> Bool {
    floor || lives == 0 || (lives < 5 && environment["LIVES_FROM"] != nil)
  }

  @Test(arguments: 0..<groups)
  func neverLockedPastItsEndOrOpenForGood(group: Int) throws {
    var tally = MadeUpLife.Tally()
    let more = Self.kept.filter {
      Self.from == 0 && $0 >= Self.people && $0 % Self.groups == group
    }
    let some = Array(stride(from: Self.from + group, to: Self.people, by: Self.groups))
    for number in some + more {
      var life = try MadeUpLife(number)
      try life.live(nights: Self.nights)
      if let wrong = life.wrong {
        Issue.record("person \(number): \(wrong)\n\(life.told)")
        print("FAILED people \(number): \(wrong)\n\(life.told)\nEND")
      }
      tally.add(life.tally)
    }
    print("LIVES people \(some.count)")
    // A life in which nothing ever locks would pass everything above.
    #expect(
      Self.isEnough(
        tally.lives, tally.locked > tally.lives * 15 && tally.unlocks > tally.lives * 3),
      "\(tally)")
    #expect(tally.most <= 20)
    // Half ask as the app does, and change something that lasts about once in two weeks.
    #expect(group % 4 < 2 || tally.lives == 0 || tally.unfinished > tally.lives, "\(tally)")
    // One in five makes plans for an evening, about once a week.
    #expect(group % 5 != 1 || tally.lives == 0 || tally.plans > tally.lives, "\(tally)")
    print("made-up lives:", tally)
  }

  /// The same lives on a phone that gives the lock what Apple gives it: files, shields, and timers by
  /// the clock on the wall. Reading files takes most of the time, so there are fewer: `PHONES=1000`.
  @Test(arguments: 0..<groups)
  func theSameOnAnIPhone(group: Int) throws {
    let phones = Self.environment["PHONES"].flatMap { Int($0) } ?? 6
    var tally = MadeUpLife.Tally()
    let some = stride(from: Self.from + group, to: phones, by: Self.groups).map { $0 + 7 }
    // One to a group, after the 6 above: each takes long, and the slowest group is the wait.
    let more = Self.keptPhones.enumerated().filter {
      Self.from == 0 && $0.element >= phones + 7 && ($0.offset + 6) % Self.groups == group
    }.map(\.element)
    for number in some + more {
      var life = try MadeUpLife(number, onIPhone: true)
      try life.live(nights: Self.nights)
      if let wrong = life.wrong {
        Issue.record("person \(number): \(wrong)\n\(life.told)")
        print("FAILED phones \(number): \(wrong)\n\(life.told)\nEND")
      }
      tally.add(life.tally)
    }
    print("LIVES phones \(some.count)")
    #expect(Self.isEnough(tally.lives, tally.locked > tally.lives * 10), "\(tally)")
    #expect(tally.most <= 20)
    print("made-up lives:", tally)
  }

  /// Lives of 5 days with a night in the middle that has an hour twice, or lacks one, wherever they fly.
  /// `CLOCKS=1000` for more.
  @Test(arguments: 0..<groups)
  func theClocksChange(group: Int) throws {
    let lives = Self.environment["CLOCKS"].flatMap { Int($0) } ?? 60
    var tally = MadeUpLife.Tally()
    let some = Array(stride(from: Self.from + group, to: lives, by: Self.groups))
    for number in some {
      var life = try MadeUpLife(number, onIPhone: true, clocksChange: true)
      try life.live(nights: 5)
      if let wrong = life.wrong {
        Issue.record("person \(number): \(wrong)\n\(life.told)")
        print("FAILED clocks \(number): \(wrong)\n\(life.told)\nEND")
      }
      tally.add(life.tally)
    }
    print("LIVES clocks \(some.count)")
    #expect(Self.isEnough(tally.lives, tally.locked > tally.lives), "\(tally)")
    #expect(tally.most <= 20)
    print("made-up lives:", tally)
  }

  /// One life again, to look at: `ONE=182 swift test --filter oneLife`.
  @Test func oneLife() throws {
    guard let one = Self.environment["ONE"].flatMap({ Int($0) }) else { return }
    var life = try MadeUpLife(one)
    try life.live(nights: Self.nights)
    #expect(life.wrong == nil, "\(life.told)\n\(life.lived.book)")
  }
}
