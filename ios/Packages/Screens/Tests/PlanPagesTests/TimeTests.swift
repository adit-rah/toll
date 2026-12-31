import Foundation
import Promises
import StandIns
import Testing
import Words

@testable import PlanPages

@Suite struct TimeTests {
  private static let pages: [PageID] = YourPlan.pages

  @Test(arguments: People.all)
  func everyTimeOnEveryPageComesFromThePlan(_ person: Person) async {
    let phone = await Phone(person)
    for (hour, state) in [(9, LockState.open), (14, .open), (21, .open), (2, .due)] {
      phone.at(1, hour, 14)
      phone.lock.pretend(state)
      let now = phone.snapshot
      var known = Set<String>()
      let plan = now.plan
      for line in (plan?.lines ?? []) + (plan?.weekend ?? []) {
        known.formUnion([line.time, line.ends].compactMap { $0 }.map { Format.time($0).plain })
      }
      for moment in now.tonight?.lines ?? [] {
        known.formUnion(
          [moment.at, moment.ends].compactMap { $0 }.map {
            Format.time($0, in: now.calendar).plain
          })
      }
      for key in [FactKey<TimeOfDay>.asleep, .awake] {
        if let time = now.facts.value(key, at: now.now) { known.insert(Format.time(time).plain) }
      }
      // What has happened is told with the times it happened at.
      for id in Self.pages where id != .planSoFar {
        let page = YourPlan.page(id, YourPlan.State(), now)
        for text in page.everything {
          for found in text.matches(of: /\d{1,2}:\d\d [ap]m|midnight|\bnoon\b/) {
            #expect(known.contains(String(found.0)), "\(id.rawValue): \(text)")
          }
        }
      }
    }
  }

  @Test(arguments: People.all)
  func everyLineOfThePlanHasItsRowAndItsPage(_ person: Person) async {
    let phone = await Phone(person)
    phone.at(1, 14)
    guard let plan = phone.snapshot.plan else {
      Issue.record("no plan")
      return
    }
    let ids = Set(phone.drawn.rows.map(\.id))
    for line in plan.lines {
      if line.kind != .alarm { #expect(ids.contains(line.kind.rawValue)) }
      let page = YourPlan.page(.why(line.kind), YourPlan.State(), phone.snapshot)
      #expect(page.main == nil)
      #expect(
        page.others.map(\.id) == (line.kind.canBeTakenOut ? ["take-out", "change"] : ["change"]))
      #expect(page.lead != nil)
    }
  }

  /// A time is never put down to nights the phone hasn't read.
  @Test(arguments: People.all)
  func aReasonClaimsNoMoreThanIsKnown(_ person: Person) async {
    let phone = await Phone(person)
    phone.at(1, 14)
    for id in Self.pages {
      let said = YourPlan.page(id, YourPlan.State(), phone.snapshot).everything.joined(
        separator: " ")
      switch person.from {
      case .typed:
        #expect(!said.contains("Apple Health"))
        // Their own time may be named as theirs, never as something the phone saw.
        #expect(!said.contains("before you usually fall asleep"), "\(id.rawValue)")
        #expect(!said.contains("steps"))
      case .steps:
        #expect(!said.contains("Apple Health"))
        #expect(!said.contains("before you usually fall asleep"), "\(id.rawValue)")
      case .sleep: break
      }
    }
    if person.from == .typed || person.from == .steps(days: 21) {
      #expect(!phone.drawn.rows.map(\.id).contains("bed"))
    }
  }
}
