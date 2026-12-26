import Foundation
@_spi(SafetyCheck) import Promises
import Synchronization
import Testing

@testable import Start

/// A question counts as asked once a page has it, not each time the app wakes in the background.
@MainActor struct QuestionShownTests {
  @Test func aQuestionIsShownWhenAPageReadsItAndOnceADay() async {
    let messages = Asker()
    let clock = Mutex(Date(timeIntervalSince1970: 1_767_265_200))  // Noon, in January.
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    let place = calendar
    let host = AppHost(
      Starter(PretendStart(Phone(), messages: messages)), phone: Silent(), keepers: [],
      sky: .toronto, clock: { clock.withLock { $0 } }, calendar: { place })
    await host.refresh()
    await host.fillIn()
    await host.wake()
    _ = host.snapshotForAll()
    #expect(messages.shown.withLock { $0 } == [])

    _ = host.snapshot()
    _ = host.snapshot()
    #expect(messages.shown.withLock { $0 } == ["ask-coffee"])
    clock.withLock { $0 += 86_400 }
    _ = host.snapshot()
    #expect(messages.shown.withLock { $0 } == ["ask-coffee", "ask-coffee"])
  }
}

private final class Asker: MessagePart {
  let shown = Mutex<[Message.ID]>([])

  func message(for snapshot: Snapshot) -> ApprovedMessage? { nil }
  func question(for snapshot: Snapshot) -> ApprovedMessage? {
    ApprovedMessage(
      Message(
        id: "ask-coffee", rank: .question, title: Phrase("Coffee?"),
        shows: DateInterval(start: snapshot.now, duration: 600), topics: []))
  }
  func shown(_ id: Message.ID, at now: Date) { shown.withLock { $0.append(id) } }
  func answered(_ id: Message.ID, _ answer: MessageAnswer, at now: Date) async {}
}

private struct Silent: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}
