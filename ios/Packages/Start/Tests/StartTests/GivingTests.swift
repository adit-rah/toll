import Foundation
import Promises
import Start
import Testing

private struct Quiet: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { true }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}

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
      Starter(PretendStart(Phone())), phone: Quiet(), keepers: [giver], sky: .toronto,
      clock: { .distantPast }, calendar: { calendar })
    await host.refresh()
    await host.fillIn()
    for _ in 0..<1000 where giver.answers.isEmpty { await Task.yield() }
    #expect(giver.answers.count == 1)
  }
}
