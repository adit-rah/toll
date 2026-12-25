import Foundation
import Promises
import Synchronization
import Testing

@testable import Start

@MainActor struct SwitchedOffTests {
  @Test func aSwitchReachesTheMessagesAndThePagesReadWhatIsOff() async {
    let messages = Switches()
    let host = AppHost(
      Starter(PretendStart(Phone(), messages: messages)), phone: Mute(), keepers: [],
      sky: .toronto, clock: { .distantPast }, calendar: { .current })
    await host.refresh()
    await host.fillIn()

    #expect(await host.carryOut(.send(.turn(message: "cards", on: false))) == nil)
    let off = host.snapshot().own[OwnKey<Set<String>>("settings.off")]
    #expect(off == ["cards"])
  }
}

private final class Switches: MessagePart {
  private let off = Mutex(Set<String>())

  func message(for snapshot: Snapshot) -> ApprovedMessage? { nil }
  func question(for snapshot: Snapshot) -> ApprovedMessage? { nil }
  func answered(_ id: Message.ID, _ answer: MessageAnswer, at now: Date) async {}
  func switchedOff() -> Set<String> { off.withLock { $0 } }
  func heard(_ command: AppCommand, at now: Date) async {
    guard case .turn(let message, let on) = command else { return }
    off.withLock { if on { $0.remove(message) } else { $0.insert(message) } }
  }
}

private struct Mute: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}
