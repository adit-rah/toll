import Foundation
import Messages
import Promises
import StageRules
import Testing
import WidgetRules

@testable import Start

/// Someone who can't get outside is never told to go, and someone who can is, from the moment they say.
@MainActor @Suite(.serialized) struct CurtainsBreakerTests {
  private func say(_ answer: String, _ life: OfferLife) async {
    life.someone.open(PageID("ask-outside"))
    await life.someone.act(.choose("answer", answer))
    await life.someone.host.settled()
    _ = life.someone.host.snapshot()
    await life.someone.host.settled()
  }

  private func data(_ path: String, _ someone: Someone) -> Data? {
    let name = (path as NSString).lastPathComponent
    return someone.iPhone.state.withLock { $0.files[name] }
      ?? (try? Data(contentsOf: someone.iPhone.folder.appending(path: name)))
  }

  private func card(_ someone: Someone, _ day: WidgetDay?) -> (said: String, tap: Bool) {
    let answer = data(WidgetAnswer.file, someone).flatMap {
      LeftFile.value(WidgetAnswer.self, in: $0)
    }
    let calendar = someone.iPhone.calendar
    let messages = Messenger(
      appName: "App", plan: DayPlan(day, calendar: calendar), history: History(),
      calendar: { calendar })
    let card = WidgetRule.card(
      at: someone.now, in: calendar, WidgetInputs(answer: answer, day: day), messages)
    return (card.voice, "\(card)".contains("I’m outside"))
  }

  private func day(_ someone: Someone) -> WidgetDay? {
    data(WidgetDay.file, someone).flatMap { LeftFile.value(WidgetDay.self, in: $0) }
  }

  @Test func theWidgetFollowsTheAnswerAtOnce() async {
    let life = await OfferLife.evening([])
    let someone = life.someone
    someone.wait(till: 7, 40)
    await someone.front()
    await someone.host.settled()
    for (answer, says) in [("no", false), ("yes", true), ("no", false), ("yes", true)] {
      await say(answer, life)
      let card = card(someone, day(someone))
      #expect(card.said.contains("Go outside") == says, "\(answer): \(card.said)")
      #expect(card.said.contains("Open the curtains") != says, "\(answer): \(card.said)")
      #expect(card.tap == says, "\(answer)")
      #expect(life.home.joined().contains("Go outside") == says, "\(answer): \(life.home)")
    }
  }

  /// The widget's file from the version before says nothing of it. It's still read, and the app's
  /// next look writes it anew.
  @Test func anOlderFileIsReadAndThenPutRight() async throws {
    let life = await OfferLife.evening([])
    let someone = life.someone
    await say("no", life)
    someone.wait(till: 7, 40)
    await someone.front()
    await someone.host.settled()
    let new = try #require(data(WidgetDay.file, someone))
    let text = String(decoding: new, as: UTF8.self)
    #expect(text.contains("\"opensCurtains\":true"), "\(text.prefix(300))")
    let old = Data(
      text.replacingOccurrences(of: "\"opensCurtains\":true,", with: "")
        .replacingOccurrences(of: ",\"opensCurtains\":true", with: "").utf8)
    let read = LeftFile.value(WidgetDay.self, in: old)
    #expect(read != nil && read?.opensCurtains == nil)
    let name = (WidgetDay.file as NSString).lastPathComponent
    if someone.iPhone.state.withLock({ $0.files[name] }) != nil {
      someone.iPhone.set { $0.files[name] = old }
    } else {
      try old.write(to: someone.iPhone.folder.appending(path: name))
    }
    await someone.launch()
    await someone.host.settled()
    #expect(day(someone)?.opensCurtains == true)
  }

  nonisolated static let pages = [
    "tonight", "your-plan", "tonight-why", "why-goOutside", "change-goOutside", "plan-for-today",
    "how-sleep-works", "sleep", "settings", "known", "plan-so-far", "doctor-notes",
    "where-today-went", "help-with-sleep", "setup-plan", "used-sleep", "used-coffee",
    "tests", "not-working", "something-changed", "ill", "still-ill", "just-the-lock",
  ]

  /// Every page that has the morning's line, at the hour it's said.
  @Test func noPageSaysGoOutside() async {
    let life = await OfferLife.evening([])
    let someone = life.someone
    await say("no", life)
    for (hour, minute) in [(7, 40), (13, 0), (20, 0)] {
      someone.wait(till: hour, minute)
      await someone.front()
      let now = someone.host.snapshot()
      for id in Self.pages {
        guard let journey = Journey(Someone.features, at: PageID(id), now) else {
          Issue.record("no page \(id)")
          continue
        }
        let said = (journey.page(now)?.shown ?? []).joined(separator: "|")
        #expect(!said.lowercased().contains("go outside"), "\(id) at \(hour): \(said)")
      }
    }
  }
}
