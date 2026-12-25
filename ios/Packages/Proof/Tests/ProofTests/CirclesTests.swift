import Proof
@_spi(SafetyCheck) import Promises
import StandIns
import Testing

extension StandInFriendsPart {
  static func approve(_ message: Message) -> ApprovedMessage { ApprovedMessage(message) }
}

struct CirclesTests {
  @Test func aHundredGroupsSayNothingAboutWhoIsUp() async {
    let found = await Circles.run(100) { StandInCircle($0, $1, $2) }
    #expect(found.isEmpty, "\(found.map(\.description).joined(separator: "\n"))")
  }

  @Test(arguments: [Leak.receipts, .lightOnWhenUp])
  func aPlantedLeakIsCaught(leak: Leak) async {
    let found = await Circles.run(10) { StandInCircle($0, $1, $2, leak: leak) }
    #expect(found.contains { $0.rule == .friendAwake })
  }
}
