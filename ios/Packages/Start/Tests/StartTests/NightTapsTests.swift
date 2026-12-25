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

/// iPhone's contacts, where someone is picked.
private final class Contacts: AskingPhone {
  let help: HelpKeeper
  private let calls = Mutex([String]())
  var made: [String] { calls.withLock { $0 } }
  init(_ help: HelpKeeper) { self.help = help }
  func ask(_ question: SystemQuestion) async -> Bool? {
    await help.pick(SomeoneToCall(name: "Robin", number: "555-0142"))
    return true
  }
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

  private func app() async -> (AppHost, Contacts, Speakerphone) {
    let choices = NightChoices(kept: nil)
    let help = HelpKeeper(choices)
    let mouth = Speakerphone()
    let calendar = calendar
    // Rolls that move: the same one every time can never pick a word that hasn't been said.
    var rolled: UInt64 = 1
    let voice = VoiceKeeper(choices) { topic in
      Speaker(
        mouth, topic: topic, calendar: { calendar }, now: { .distantPast },
        sleep: { _ in try? await Task.sleep(for: .seconds(60)) }, alarm: { _ in nil },
        random: {
          rolled = rolled &* 6_364_136_223_846_793_005 &+ 1
          return rolled
        })
    }
    let contacts = Contacts(help)
    let host = AppHost(
      Starter(PretendStart()), phone: contacts, keepers: [help, voice], sky: .toronto,
      clock: { .distantPast }, calendar: { calendar })
    await host.refresh()
    return (host, contacts, mouth)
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
    let (host, contacts, _) = await app()
    await tap(.tap("person"), on: .help, host)
    #expect(contacts.made == ["5550142"])
  }

  @Test func playSpeaksAndSaysSo() async throws {
    let (host, _, mouth) = await app()
    await tap(.tap("play"), on: .cantSleep, host)
    try await Task.sleep(for: .milliseconds(200))
    #expect(host.snapshot().own[.listening] != nil)
    #expect(!mouth.said.isEmpty)
  }
}
