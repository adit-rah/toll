import Foundation
import Promises
import StandIns
import Testing

@testable import Messages
@testable import Start

private let utc: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = .gmt
  return calendar
}()

private struct NobodyToAsk: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { true }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}

/// What someone taps on a page reaches the messages, through the door the start puts them behind.
@MainActor struct HeardTests {
  let now = Date(timeIntervalSince1970: 1_798_140_000)
  let messenger = Messenger(
    appName: "x", plan: StandInPlan(People.all[0]), calendar: { utc })

  private func host() async -> AppHost {
    let now = now
    let host = AppHost(
      Starter(PretendStart(messages: messenger)), phone: NobodyToAsk(), keepers: [], sky: .toronto,
      clock: { now }, calendar: { utc })
    await host.refresh()
    return host
  }

  @Test func notNowOnAPageHoldsTheQuestionForTheDay() async {
    let host = await host()
    _ = await host.carryOut(.send(.plan(.answer(UUID(), yes: false))))
    #expect(messenger.history.held["offer-earlier"] == now)
  }

  @Test func anAnswerToAMessageIsTakenOnce() async {
    let host = await host()
    _ = await host.carryOut(.send(.answer(message: "ask-coffee", .yes)))
    #expect(messenger.history.kinds["ask-coffee"]?.done == 1)
  }
}
