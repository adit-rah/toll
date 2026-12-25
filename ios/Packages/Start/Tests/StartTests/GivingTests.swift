import Foundation
import Promises
import Start
import Testing

/// Takes the way it's handed and sends one gift along it.
@MainActor private final class Giver: GivingPart {
  var changed: () -> Void = {}
  var answers: [Bool] = []
  func fill(_ snapshot: inout Snapshot) {}
  func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? { nil }
  func forget() async {}
  func give(through send: @escaping (AppCommand) async -> Bool) async {
    let lake = WindowID(rawValue: "lake")
    answers.append(await send(.friends(.give(lake, receipt: Data([1]), to: UUID()))))
  }
}

@MainActor struct GivingTests {
  @Test func aPartThatGivesIsHandedTheWayOnceEverythingIsRead() async {
    let giver = Giver()
    var toronto = Calendar(identifier: .gregorian)
    toronto.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    let calendar = toronto
    let host = AppHost(
      Starter(PretendStart(Phone())), phone: SaysYes(), keepers: [giver], sky: .toronto,
      clock: { .distantPast }, calendar: { calendar })
    await host.refresh()
    await host.fillIn()
    #expect(giver.answers.count == 1)
  }
}
