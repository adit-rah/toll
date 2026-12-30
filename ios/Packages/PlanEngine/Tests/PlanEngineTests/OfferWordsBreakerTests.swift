import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Every time that a yes changes is on the page, on the right nights, and no other time is.
@Suite struct OfferWordsBreakerTests {
  typealias Hours = UsualHours.Hours
  static let week = Hours(lock: .init(23), unlock: .init(7))

  static let people: [(String, [Int: Hours])] = [
    ("alike", [:]),
    (
      "weekends",
      [
        6: .init(lock: .init(23, 45), unlock: .init(8)),
        7: .init(lock: .init(23, 45), unlock: .init(8)),
      ]
    ),
    ("thursday", [5: .init(lock: .init(22, 15), unlock: .init(6))]),
    (
      "both",
      [
        5: .init(lock: .init(22, 15), unlock: .init(6)),
        6: .init(lock: .init(0, 30), unlock: .init(9)),
        7: .init(lock: .init(0, 30), unlock: .init(9)),
      ]
    ),
    ("friday", [6: .init(lock: .init(0, 30), unlock: .init(9))]),
    (
      "two",
      [
        6: .init(lock: .init(0, 30), unlock: .init(9)), 7: .init(lock: .init(1), unlock: .init(10)),
      ]
    ),
    ("lateThursday", [5: .init(lock: .init(23, 15), unlock: .init(7))]),
    ("noSaturdays", [:]),
  ]

  static let changes: [PlanChange] = [
    .earlier(lock: .init(22, 45)), .lockSooner(.init(22, 30)), .goBack(lock: .init(23, 30)),
    .lockLater(.init(0)), .oneWeekday(weekday: 5, lock: .init(23, 30)),
    .weekends(lock: .init(0), unlock: .init(8)),
    .steadyMornings(wake: .init(7), weekendWake: .init(8)),
  ]

  @Test(arguments: people.indices) func everyTimeIsOnThePage(_ person: Int) {
    let (name, own) = Self.people[person]
    var hours = UsualHours(every: Self.week)
    for (day, held) in own { hours.byWeekday[day] = held }
    if name == "noSaturdays" { hours.byWeekday[7] = nil }
    let world = World(lock: FakeLock(hours))
    let now = world.at(3, 18)
    for change in Self.changes {
      let offer = PlanOffer(id: UUID(), change: change, ends: now)
      let said = world.planner.words(for: offer, name: "App", at: now)
      let text = [said.title.text, said.detail?.text ?? "", said.accept.text].joined(separator: " ")
      let commands = world.planner.read(at: now) { $0.commands(for: change) }
      guard case .setUsual(let after)? = commands.first else { continue }
      check(name, change, text, hours.byWeekday, after.byWeekday)
    }
  }

  /// A daytime lock and a big day's second alarm move with no yes, so they change no sentence.
  @Test(arguments: people.indices) func aDaytimeLockAndASecondAlarmChangeNothingSaid(
    _ person: Int
  ) async {
    let (name, own) = Self.people[person]
    var hours = UsualHours(every: Self.week)
    for (day, held) in own { hours.byWeekday[day] = held }
    if name == "noSaturdays" { hours.byWeekday[7] = nil }
    let plain = World(lock: FakeLock(hours))
    let lock = FakeLock(hours)
    lock.hold(
      DaytimeLock(
        id: UUID(), name: "Work", weekdays: [2, 3, 4, 5, 6], from: .init(9), to: .init(17)))
    let busy = World(lock: lock)
    let now = busy.at(3, 18)
    let big = busy.night(6)
    _ = await busy.planner.send(.comingUp(first: big, last: big), at: now)
    for change in Self.changes {
      let offer = PlanOffer(id: UUID(), change: change, ends: now)
      let said = busy.planner.words(for: offer, name: "App", at: now)
      #expect(said == plain.planner.words(for: offer, name: "App", at: now), "\(name) \(change)")
      let commands = busy.planner.read(at: now) { $0.commands(for: change) }
      #expect(commands.count == 1, "\(name): \(commands)")
      guard case .setUsual(let after)? = commands.first else { continue }
      let text = [said.title.text, said.detail?.text ?? "", said.accept.text].joined(separator: " ")
      check(name, change, text, hours.byWeekday, after.byWeekday)
    }
  }

  private static let days = [
    "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday",
  ]

  private func check(
    _ name: String, _ change: PlanChange, _ text: String, _ before: [Int: Hours],
    _ after: [Int: Hours]
  ) {
    let title = text.prefix { $0 != "?" }
    for (day, held) in after {
      let own = [
        "On \(Self.days[day - 1])s, at ", day >= 6 ? "On Friday and Saturday, at " : "-",
      ].compactMap { text.range(of: $0).map { text[$0.upperBound...] } }.first
      if held.lock != before[day]?.lock {
        let time = PlanWords.time(held.lock)
        if let own {
          #expect(own.hasPrefix(time), "\(name) \(day) \(text)")
        } else {
          #expect(text.contains(time), "\(name) \(day) at \(time): \(text)")
          switch change {
          case .oneWeekday, .weekends, .steadyMornings: break
          default: #expect(title.contains(time), "\(name) \(day) at \(time): \(text)")
          }
        }
      } else {
        #expect(own == nil, "\(name) \(day) doesn't move: \(text)")
        // "From now on" is every night, so one that stays where it is has no other time said.
        if change.name == "earlier" {
          #expect(title.contains(PlanWords.time(held.lock)), "\(name) \(day)")
        }
      }
      if held.unlock != before[day]?.unlock {
        #expect(text.contains(PlanWords.time(held.unlock)), "\(name) \(day): \(text)")
      }
    }
  }

  /// The first step before the clocks change is tonight's only on that evening.
  @Test func theStepsStartWhenThePageSays() {
    let world = World(
      lock: FakeLock(UsualHours(every: Self.week)), first: Night(year: 2027, month: 3, day: 7))
    for (day, hour) in [(1, 9), (1, 18), (2, 20), (3, 0), (3, 9), (3, 13), (3, 20), (3, 22)] {
      let now = world.at(day, 0).addingTimeInterval(Double(hour * 3600))
      guard let offer = world.planner.offer(at: now) else {
        continue
      }
      let text = world.planner.words(for: offer, name: "App", at: now).detail?.text ?? ""
      #expect(
        text.contains(day == 3 && hour >= 12 ? "from tonight" : "from Wednesday"), "\(day) \(hour)")
    }
  }
}
