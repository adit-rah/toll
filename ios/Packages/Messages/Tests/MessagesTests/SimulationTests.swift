import Foundation
import Promises
import Testing

@testable import Messages

/// Made-up people for 60 days: 150 on every change, and 1,000 with `PEOPLE=1000`.
struct SimulationTests {
  static let people = Int(ProcessInfo.processInfo.environment["PEOPLE"] ?? "") ?? 150
  static let groups = 16

  @Test(arguments: 0..<groups) func sixtyDays(_ group: Int) async {
    var sent = 0
    for seed in stride(from: group, to: Self.people, by: Self.groups) {
      var life = SimulatedLife(seed)
      await life.live()
      let found = life.faults + Self.broken(life.delivered)
      #expect(found.first == nil, "person \(seed), \(found.count) faults")
      sent += life.delivered.count
      if !found.isEmpty { return }
    }
    #expect(sent > Self.people, "the simulation sends something")
  }

  private static func broken(_ delivered: [SimulatedLife.Delivered]) -> [String] {
    var found: [String] = []
    let all = delivered.sorted { $0.planned.at < $1.planned.at }
    var last: [Recipe.Slot: Date] = [:]
    var friends: [String: [String]] = [:]
    var previous: Date?
    for each in all {
      let planned = each.planned
      let message = planned.message.message
      let at = planned.at
      func fault(_ what: String) { found.append("\(what): \(message.id) at \(at)") }

      // One a day and one a night from the app.
      if planned.slot == .day || planned.slot == .night {
        if let before = last[planned.slot], at.timeIntervalSince(before) < 16 * 3600 {
          fault("a second one in the \(planned.slot.rawValue)")
        }
        last[planned.slot] = at
      }
      if planned.slot == .friend {
        let evening = Night(containing: at, in: each.calendar)
        // An evening by the clock it was counted on.
        let zone = each.calendar.timeZone.identifier
        friends["\(evening.month)/\(evening.day) \(zone)", default: []].append(message.id)
      }
      if let previous, at.timeIntervalSince(previous) < 60 { fault("two at once") }
      previous = at

      let parts = each.calendar.dateComponents([.hour, .minute], from: at)
      let clock = TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
      func after(_ start: TimeOfDay, _ end: TimeOfDay) -> Int {
        (end.minutes - start.minutes + 1440) % 1440
      }
      let asleep = after(each.hours.lock, clock) < after(each.hours.lock, each.hours.wake)
      if asleep, planned.sound { fault("a sound after the lock") }
      if asleep, !message.topics.isDisjoint(with: Rules.notAtNight), planned.slot != .friend {
        fault("asked or offered at night")
      }
      if asleep, message.topics.contains(.windows) { fault("a shop message at night") }

      let text = "\(message.title.text) \(message.detail?.text ?? "")".lowercased()
      if message.topics.contains(.friends), text.contains("awake") || text.contains("seen") {
        fault("says a friend is awake")
      }
      if !each.situation.isDisjoint(with: [.troubleSleeping, .newBaby]),
        text.contains("you slept") || text.contains("fall asleep")
      {
        fault("a sleep time")
      }
    }
    for (evening, ids) in friends {
      if ids.count > 3 { found.append("\(ids.count) from friends on \(evening)") }
      let beds = ids.filter { $0.hasPrefix("go-to-bed.") }
      if Set(beds).count < beds.count { found.append("two go to bed from one friend \(evening)") }
    }
    return found
  }
}
