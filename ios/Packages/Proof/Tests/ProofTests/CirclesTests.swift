import Foundation
@_spi(SafetyCheck) import Promises
import Proof
import StandIns
import Testing

extension NotingFriends {
  static func approve(_ message: Message) -> ApprovedMessage { ApprovedMessage(message) }
}

/// Groups that have broken a rule once. They always run. Add the seed a failure prints, and keep it.
let groupsOnceFailed: [Int] = []

struct CirclesTests {
  @Test func aHundredGroupsSayNothingAboutWhoIsUp() async {
    let shared: MakeCircle = { StandInCircle($0, $1, $2) }
    let found = await Circles.run(
      count(of: 100, orOnABranch: 30), also: groupsOnceFailed, circle: shared)
    #expect(found.isEmpty, "\(found.map(\.description).joined(separator: "\n"))")
  }

  @Test func theSharedStandInSaysNothingAtAll() async {
    let shared: MakeCircle = { people, _, _ in SharedCircle(people) }
    let found = await Circles.run(
      count(of: 100, orOnABranch: 20), also: groupsOnceFailed, circle: shared)
    #expect(found.isEmpty, "\(found.map(\.description).joined(separator: "\n"))")
  }

  @Test func aNoteSentInTheSmallHoursIsCaught() async {
    let found = await Circles.run(10) { StandInCircle($0, $1, $2, leak: .sendsAtNight) }
    #expect(found.contains { $0.rule == .sentAtNight })
  }

  @Test(arguments: [Leak.receipts, .lightOnWhenUp])
  func aPlantedLeakIsCaught(leak: Leak) async {
    let found = await Circles.run(10) { StandInCircle($0, $1, $2, leak: leak) }
    #expect(found.contains { $0.rule == .friendAwake })
  }
}

/// The friends stand-in every part shares, as it comes.
struct SharedCircle: Circle {
  let parts: [StandInFriendsPart]

  init(_ people: [Person]) {
    parts = people.map { _ in StandInFriendsPart(StandInFriends.some(people.count - 1)) }
  }

  func meet(at now: Date) async {}
  func friends(_ member: Int) -> any FriendsPart { parts[member] }
  func happened(_ member: Int, _ event: PhoneEvent, at now: Date) async {}
  func send(_ member: Int, _ command: LockCommand, at now: Date) async {}
}
