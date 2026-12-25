import AllPages
import CantSleepPages
import Foundation
import Promises
import Proof
import Start
import StartKeepers
import Testing
import Voice

private final class Silent: Mouth {
  func open() -> Bool { false }
  func say(_ word: String, loudness: Float) async {}
  var isAloud: Bool { true }
  func pause() {}
  func close() {}
}

/// Every page the app has is tapped, and whatever it sends or asks has to have someone to take it.
@MainActor struct NeedsTests {
  private func keepers() -> [any Keeper] {
    let choices = NightChoices(kept: nil)
    let voice = VoiceKeeper(choices) { topic in
      Speaker(
        Silent(), topic: topic, calendar: { .current }, now: { .distantPast }, sleep: { _ in },
        alarm: { _ in nil }, random: { 0 })
    }
    let own: [any Keeper] = [
      HelpKeeper(choices), voice, SetupKeeper(kept: nil), HealthKeeper(kept: nil),
      LockFeelKeeper(),
    ]
    let found = PartContext(kept: nil).found
    return own + found.compactMap { $0 as? any Keeper }
  }

  @Test func everyPagesCommandsAndQuestionsAreTaken() async {
    let walked = await Walked.everywhere.value
    // The walk is worthless if it sends nothing.
    #expect(walked.parts.contains(VoiceCommand.part))
    #expect(walked.questions.contains(.chooseContact))
    // The developer row's part is the app's own, and so are the questions that need the lock. The host
    // takes what's said about the app itself, as `TroubleCardTests` tries.
    let taken = Set(keepers().map(\.part)).union(["app", "trouble", NotBuilt.developerPart])
    #expect(walked.parts.subtracting(taken) == [])
    let answered = SystemQuestion.answered.union([
      .screenTime, .chooseApps, .chooseAlwaysOpen, .health,
    ])
    #expect(walked.questions.subtracting(answered) == [])
  }

  /// Kinds of command no part takes yet. It only gets shorter.
  static let notTaken: Set<String> = ["evening", "window"]

  @Test func everyCommandAPageCanSendHasAPartThatTakesIt() async {
    let walked = await Walked.everywhere.value
    var phone = Phone()
    phone.seat = .standIn
    let host = AppHost(
      Starter(PretendStart(phone)), phone: Silently(), keepers: keepers() + [Developers()],
      sky: .toronto, clock: { .distantPast }, calendar: { .current }, trouble: AllIsWell())
    await host.refresh()
    var dropped: Set<String> = []
    for command in walked.commands {
      if await host.carryOut(.send(command)) != nil {
        dropped.insert(String("\(command)".prefix { $0 != "(" }))
      }
    }
    #expect(dropped == Self.notTaken)
  }

  @Test func noTapLeadsNowhere() async {
    let walked = await Walked.everywhere.value
    let drawn = Set((AllPages.features + [NotBuilt.self]).flatMap { $0.pages })
    #expect(walked.opens.subtracting(drawn).map(\.rawValue).sorted() == [])
  }
}

/// The app's own, behind the developers' row.
private final class Developers: Keeper {
  let part = NotBuilt.developerPart
  var changed: () -> Void = {}
  func carryOut(_ command: OwnCommand) {}
  func write(into own: inout OwnState) {}
  func forget() {}
}

/// The app always has this part, and it's the host that hands it what was said.
private struct AllIsWell: TroublePart {
  func snag() -> Snag? { nil }
  func toTell(at now: Date, in calendar: Calendar, isNight: Bool) -> Snag.What? { nil }
  func heard(at now: Date) async {}
  func look() async {}
}

struct Silently: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { true }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}

private struct Walked: Sendable {
  /// Once for all who ask, on a thread of its own. It takes seconds, and a test that times something
  /// would be timing this if it ran on the main thread or on one of the few that tasks share.
  static let everywhere = Task {
    await withCheckedContinuation { done in
      let thread = Thread {
        var walked = Walked()
        for feature in AllPages.features + [NotBuilt.self] { walked.walk(feature) }
        done.resume(returning: walked)
      }
      thread.stackSize = 8 << 20
      thread.start()
    }
  }

  var parts: Set<String> = []
  var questions: Set<SystemQuestion> = []
  var opens: Set<PageID> = []
  var commands: [AppCommand] = []

  mutating func walk<F: Feature>(_ feature: F.Type) {
    for moment in Pages.moments {
      for page in feature.pages {
        var states = [feature.start(page, moment.now)]
        // Two taps deep, which reaches what a choice on the page turns on.
        for _ in 0..<2 {
          states = states.flatMap { tap(feature, page, $0, moment.now) }
        }
      }
    }
  }

  private mutating func tap<F: Feature>(
    _ feature: F.Type, _ page: PageID, _ state: F.State, _ now: Snapshot
  ) -> [F.State] {
    feature.page(page, state, now).taps(at: now.now).map { input in
      var next = state
      var steps = feature.tap(input, on: page, &next, now)
      for case .ask(let question) in steps {
        questions.insert(question)
        steps += feature.tap(.answered(question, true), on: page, &next, now)
      }
      for case .send(let command) in steps where !commands.contains(command) {
        commands.append(command)
        if case .own(let own) = command { parts.insert(own.part) }
      }
      for case .go(let next) in steps { opens.insert(next) }
      return next
    }
  }
}
