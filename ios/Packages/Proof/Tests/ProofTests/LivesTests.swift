import Foundation
import Promises
import StandIns
import Testing

@testable import Proof

struct LivesTests {
  static func rig(_ fault: Fault?) -> MakeRig {
    { StandInRig($0, $1, fault: fault) }
  }

  @Test func aThousandPeopleForSixtyDaysBreakNoRule() async {
    let found = await Lives.run(1000, rig: Self.rig(nil))
    #expect(found.isEmpty, "\(found.prefix(20).map(\.description).joined(separator: "\n"))")
  }

  @Test(arguments: [
    (Fault.staysLocked, Rule.lockedPastUnlock),
    (.forgetsToRelock, .unlockedForGood),
    (.locksTooLong, .lockTooLong),
    (.asksTwice, .twoQuestions),
    (.remindsTwice, .tooManyFromTheApp),
    (.friendsFlood, .tooManyFromFriends),
    (.ringsAtNight, .soundAfterLock),
    (.ringsAtNight, .newAfterLock),
    (.asksAtNight, .newAfterLock),
    (.talksSleep, .sleepTimeWhenOff),
  ])
  func aPlantedFaultIsCaughtByItsRule(fault: Fault, rule: Rule) async {
    let found = await Lives.run(60, days: 30, rig: Self.rig(fault))
    #expect(found.contains { $0.rule == rule }, "\(Set(found.map(\.rule.rawValue)))")
  }

  @Test func theSharedStandInsBreakNoRule() async {
    let found = await Lives.run(40) { person, _ in SharedRig(person) }
    #expect(found.isEmpty, "\(found.map(\.description).joined(separator: "\n"))")
  }

  @Test func theSameNumberIsTheSameLife() {
    for number in [0, 11, 12, 999] {
      let a = Life(number: number)
      let b = Life(number: number)
      #expect(a.person.asleep == b.person.asleep && a.person.timeZone == b.person.timeZone)
      #expect(a.start == b.start)
    }
    #expect((0..<12).map { Life(number: $0).person.id } == People.all.map(\.id))
  }

  /// The made-up world has to hold what it claims to, or passing means little.
  @Test func theLivesCrossBothClockChanges() {
    var offsets: Set<Int> = []
    for life in (0..<2).map(Life.init(number:)) {
      let calendar = life.person.calendar
      let zone = calendar.timeZone
      let first = zone.secondsFromGMT(for: life.start.date(at: .init(12), in: calendar)!)
      let last = zone.secondsFromGMT(
        for: life.start.adding(59, in: calendar).date(at: .init(12), in: calendar)!)
      offsets.insert(last - first)
    }
    #expect(offsets == [3600, -3600])
  }
}

/// The stand-ins every part shares, as they come.
struct SharedRig: Rig {
  let lock: any LockPart
  let plan: any PlanPart
  let messages: (any MessagePart)? = StandInMessages()

  init(_ person: Person) {
    lock = StandInLock(person)
    plan = StandInPlan(person)
  }

  func happened(_ event: PhoneEvent, at now: Date, calendar: Calendar) async {}
}
