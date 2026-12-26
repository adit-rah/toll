import Foundation
import Promises
import StandIns
import Testing

@testable import Proof

/// CI asks for fewer on a branch, to be quick. Unset, it's all of them.
func count(of all: Int, orOnABranch few: Int) -> Int {
  ProcessInfo.processInfo.environment["PROOF_QUICK"] == "1" ? few : all
}

/// Lives that have broken a rule once. They always run. Add the seed a failure prints, and keep it.
/// A seed is the same life only while `World` is the same, so a fault also gets a test of its own
/// where it was made.
// 8, 22, 54: a planned lock filed under another night.
// 20, 26: new times saved during a lock. 691: a pause lifted during a lock set by hand.
// 785, 955: a lock ended early when another night's skip ran out.
let onceFailed: [Int] = [8, 22, 54, 20, 26, 691, 785, 955]

struct LivesTests {
  static func rig(_ fault: Fault?) -> MakeRig {
    { StandInRig($0, $1, fault: fault) }
  }

  @Test func aThousandPeopleForSixtyDaysBreakNoRule() async {
    let found = await Lives.run(
      count(of: 1000, orOnABranch: 120), also: onceFailed, rig: Self.rig(nil))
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
    (.endsEarly, .endedEarly),
    (.endsLater, .endsLater),
  ])
  func aPlantedFaultIsCaughtByItsRule(fault: Fault, rule: Rule) async {
    let found = await Lives.run(24, days: 20, rig: Self.rig(fault))
    #expect(found.contains { $0.rule == rule }, "\(Set(found.map(\.rule.rawValue)))")
  }

  @Test func theSharedStandInsBreakNoRule() async {
    let shared: MakeRig = { person, _ in SharedRig(person) }
    let found = await Lives.run(
      count(of: 200, orOnABranch: 40), also: onceFailed, rig: shared)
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
