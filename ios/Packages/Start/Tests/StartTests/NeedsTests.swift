import AllPages
import CantSleepPages
import Foundation
import Pages
import Promises
import Proof
import SavedFiles
import SettingsPages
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

/// Tapping every page is long work, so it's done once, and off the main actor. A test that counts
/// seconds, or is patient for only so many, waits for it to be over before it starts.
let everyTap = Task.detached { Walked.everything() }

/// Every page the app has is tapped, and whatever it sends or asks has to have someone to take it.
@MainActor struct NeedsTests {
  private func parts(kept: URL? = nil) -> [any HostedPart] {
    let own: [any HostedPart] = [
      SetupKeeper(kept: nil), HealthKeeper(kept: nil),
      LockFeelKeeper(kept: nil, files: PlainFiles(PhoneDisk())),
      PlaceKeeper(Sense(), clock: { .distantPast }, keepSky: { _, _ in true }),
    ]
    let context = PartContext(
      kept: kept,
      speaker: { topic in
        Speaker(
          Silent(), topic: topic, calendar: { .current }, now: { .distantPast }, sleep: { _ in },
          alarm: { _ in nil }, random: { 0 })
      })
    return own + context.found
  }

  @Test func everyPagesCommandsAndQuestionsAreTaken() async {
    let walked = await everyTap.value
    // The walk is worthless if it sends nothing.
    #expect(walked.parts.contains(VoiceCommand.part))
    #expect(walked.questions.contains(.chooseContact))
    // The developer row's part is the app's own, and so are the questions that need the lock. The host
    // takes what's said about the app itself, as `TroubleCardTests` tries.
    let taken = Set(parts().compactMap { $0 as? any Keeper }.flatMap { [$0.part] + $0.alsoTakes })
      .union(parts().compactMap { ($0 as? ShopKeeper)?.part })
      .union(NightKeeper.parts).union(["app", "trouble", NotBuilt.developerPart, PlaceOrder.part])
    #expect(walked.parts.subtracting(taken) == [])
    let answered = SystemQuestion.answered.union([
      .screenTime, .chooseApps, .chooseAlwaysOpen, .health, .location,
    ])
    #expect(walked.questions.subtracting(answered) == [])
  }

  /// Kinds of command no part takes yet. It only gets shorter.
  static let notTaken: Set<String> = []
  /// Taken only while free time is on, which it isn't here. The evening's own tests send them then.
  static let refusedNow: Set<String> = ["evening.addFreeTime", "evening.endFreeTime"]

  @Test func everyCommandAPageCanSendHasAPartThatTakesIt() async throws {
    // A part with nowhere to keep things takes nothing.
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let walked = await everyTap.value
    var phone = Phone()
    phone.seat = .standIn
    let host = AppHost(
      Starter(PretendStart(phone)), phone: Silently(),
      keepers: parts(kept: folder) + [Developers()],
      sky: .toronto, clock: { .distantPast }, calendar: { .current }, trouble: AllIsWell())
    await host.refresh()
    var dropped: Set<String> = []
    for command in walked.commands {
      if await host.carryOut(.send(command)) != nil {
        // The evening's are told apart, so that one nobody takes can't hide behind the others.
        let (part, asked) =
          if case .evening(let own) = command { ("evening.", "\(own)") } else { ("", "\(command)") }
        dropped.insert(part + asked.prefix { $0 != "(" })
      }
    }
    #expect(dropped == Self.notTaken.union(Self.refusedNow))
  }

  @Test func everythingAPageOffersToShareCanBeShared() async {
    let walked = await everyTap.value
    #expect(!walked.shares.isEmpty)
    // As iPhone's sheet takes them: words, or a link.
    let stuck = walked.shares.filter {
      if case .invitation = $0 { false } else { $0.words == nil }
    }
    #expect(stuck == [])
  }

  @Test func noTapLeadsNowhere() async {
    let walked = await everyTap.value
    let drawn = Set(Walked.features.flatMap { $0.pages })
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

struct Walked: Sendable {
  var parts: Set<String> = []
  var questions: Set<SystemQuestion> = []
  var opens: Set<PageID> = []
  var commands: [AppCommand] = []
  var shares: [Shared] = []

  static var features: [any Feature.Type] { AllPages.features + [NotBuilt.self] }

  static func everything() -> Walked {
    var walked = Walked()
    for feature in features { walked.walk(feature) }
    return walked
  }

  mutating func walk<F: Feature>(_ feature: F.Type) {
    for moment in Pages.moments {
      var now = moment.now
      // As the app shows them: what it can't do yet isn't there to tap.
      now.own.hideInSettings(SettingsPart.notYet)
      for page in feature.pages {
        var states = [feature.start(page, now)]
        // Two taps deep, which reaches what a choice on the page turns on.
        for _ in 0..<2 {
          states = states.flatMap { tap(feature, page, $0, now) }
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
      for case .share(let shared) in steps { shares.append(shared) }
      return next
    }
  }
}
