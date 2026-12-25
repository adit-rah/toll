import CantSleepPages
import Foundation
import Promises
import StartKeepers
import Synchronization
import Testing
import Voice

@testable import Start

private final class Speakerphone: Mouth {
  var said: [String] = []
  var isAloud: Bool { true }
  func open() -> Bool { true }
  func say(_ word: String, loudness: Float) async { said.append(word) }
  func pause() {}
  func close() {}
}

private final class Calls: AskingPhone {
  private let calls = Mutex([String]())
  var made: [String] { calls.withLock { $0 } }
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool {
    calls.withLock { $0.append(number) }
    return true
  }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}

/// The night pages' buttons, on the app's own parts: each one does something.
@MainActor struct NightTapsTests {
  private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    return calendar
  }()

  private func app(
    picks person: SomeoneToCall? = SomeoneToCall(name: "Robin", number: "555-0142")
  ) async -> (AppHost, Calls, Speakerphone) {
    let mouth = Speakerphone()
    let calendar = calendar
    // Rolls that move: the same one every time can never pick a word that hasn't been said.
    var rolled: UInt64 = 1
    let speaker: PartContext.MakeSpeaker = { topic in
      Speaker(
        mouth, topic: topic, calendar: { calendar }, now: { .distantPast },
        sleep: { _ in try? await Task.sleep(for: .seconds(60)) }, alarm: { _ in nil },
        random: {
          rolled = rolled &* 6_364_136_223_846_793_005 &+ 1
          return rolled
        })
    }
    let calls = Calls()
    // Made the way the app makes it.
    let found = PartContext(kept: nil, speaker: speaker, chooseContact: { person }).found
    let host = AppHost(
      Starter(PretendStart()), phone: calls, keepers: found, sky: .toronto,
      clock: { .distantPast }, calendar: { calendar })
    await host.refresh()
    return (host, calls, mouth)
  }

  /// A tap, and whatever iPhone answers back to the page, as the stage passes it on.
  private func tap(_ input: PageInput, on page: PageID, _ host: AppHost) async {
    var state = CantSleepFlow.start(page, host.snapshot())
    var inputs = [input]
    while let next = inputs.first {
      inputs.removeFirst()
      for step in CantSleepFlow.tap(next, on: page, &state, host.snapshot()) {
        if let answer = await host.carryOut(step) { inputs.append(answer) }
      }
    }
  }

  @Test func callSomeoneIKnowAsksWhoAndCallsThem() async {
    let (host, calls, _) = await app()
    await tap(.tap("person"), on: .help, host)
    #expect(calls.made == ["5550142"])
  }

  @Test func whenNobodyIsPickedNobodyIsCalled() async {
    let (host, calls, _) = await app(picks: nil)
    #expect(await host.carryOut(.ask(.chooseContact)) == .answered(.chooseContact, false))
    await tap(.tap("person"), on: .help, host)
    #expect(calls.made == [] && host.snapshot().own[.justPicked] == nil)
  }

  @Test func whoWasChosenIsShownAndForgottenWithEverythingElse() async throws {
    let (host, _, _) = await app()
    let robin = SomeoneToCall(name: "Robin", number: "555-0142")
    let keep = try OwnCommand(HelpCommand.part, HelpCommand.callFirst(robin))
    #expect(await host.carryOut(.send(.own(keep))) == nil)
    #expect(host.snapshot().own.callFirst == robin)
    _ = await host.carryOut(.send(.lock(.deleteEverything)))
    #expect(host.snapshot().own.callFirst == nil)
  }

  @Test func playSpeaksAndSaysSo() async throws {
    let (host, _, mouth) = await app()
    await tap(.tap("play"), on: .cantSleep, host)
    try await Task.sleep(for: .milliseconds(200))
    #expect(host.snapshot().own[.listening] != nil)
    #expect(!mouth.said.isEmpty)
  }
}
