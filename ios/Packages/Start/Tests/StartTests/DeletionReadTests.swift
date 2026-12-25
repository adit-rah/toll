import Foundation
import Promises
import Testing

@testable import Start

@MainActor struct DeletionReadTests {
  @Test func theStartIsToldThatHowDeletingEndedWasRead() async {
    let phone = PretendStart(Phone())
    let host = AppHost(
      Starter(phone), phone: Deaf(), keepers: [Reader()], sky: .toronto,
      clock: { .distantPast }, calendar: { .current })
    await host.refresh()

    #expect(await host.carryOut(.send(.evening(.iWentOutside))) == nil)
    #expect(phone.asked.contains("deletion read"))
  }
}

@MainActor private final class Reader: HostedPart {
  var changed: () -> Void = {}
  func fill(_ snapshot: inout Snapshot) {}
  func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? { .deletionRead }
  func forget() {}
}

private struct Deaf: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}
