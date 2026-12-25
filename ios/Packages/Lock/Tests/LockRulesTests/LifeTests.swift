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
  static let nights = 60
  static let groups = 20
  /// Lives that once found a fault. They're lived every time, however many others are.
  static let kept = [28, 49, 55, 85, 182, 605, 861, 903]

  @Test(arguments: 0..<groups)
  func neverLockedPastItsEndOrOpenForGood(group: Int) throws {
    var tally = MadeUpLife.Tally()
    let more = Self.kept.filter { $0 >= Self.people && $0 % Self.groups == group }
    for number in Array(stride(from: group, to: Self.people, by: Self.groups)) + more {
      var life = try MadeUpLife(number)
      try life.live(nights: Self.nights)
      if let wrong = life.wrong { Issue.record("person \(number): \(wrong)\n\(life.told)") }
      tally.add(life.tally)
    }
    // A life in which nothing ever locks would pass everything above.
    #expect(tally.locked > tally.lives * 15 && tally.unlocks > tally.lives * 5, "\(tally)")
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
