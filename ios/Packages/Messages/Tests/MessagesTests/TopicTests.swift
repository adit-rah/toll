import Foundation
import Promises
import SafetyCheck
import StandIns
import Testing

@testable import Messages

/// What a message says about itself is all the safety check reads, so it's checked two ways: against
/// its words, and as a table of who sees what.
struct TopicTests {
  private static var words: [(String, Regex<Substring>, Message.Topic)] {
    [
      ("nap", /\bnap\b/, .nap), ("earlier", /\bearlier\b/, .earlierLock),
      ("sleep length", /\bslept\b|hours of sleep|\bsleep for \d/, .sleepLength),
      ("wake", /\bwake/, .sleepTimes),
    ]
  }

  @Test func aSentenceHasTheTopicForWhatItSays() {
    for each in EveryRecipeTests.seen {
      let message = each.message
      let said = [message.title, message.detail].compactMap { $0?.text }
      let text = (said + message.buttons.map(\.label.text)).joined(separator: " ").lowercased()
      for (name, pattern, topic) in Self.words where text.contains(pattern) {
        // "Go back" speaks of the earlier nights it undoes.
        let undoes = topic == .earlierLock && message.topics.contains(.goingBack)
        #expect(
          message.topics.contains(topic) || undoes, "\(each.recipe.id) says \(name): \(text)")
      }
    }
  }

  private static let situations: [(String, Situation, unasked: Bool)] = [
    ("lock", .justTheLock, false), ("sleep", .troubleSleeping, false),
    ("health", .healthCaution, false), ("unasked", [], true), ("baby", .newBaby, false),
    ("grief", .hardTime, false), ("ill", .ill, false), ("away", .away, false),
    ("shifts", .shifts, false), ("big", .somethingBig, false), ("ramadan", .ramadan, false),
    ("short", .veryShortNight, false),
  ]

  private static func cell(_ recipe: Recipe, _ situation: Situation, unasked: Bool) -> String {
    let asks = messenger()
    // A daytime moment where there is one, so the night's own rules stay out of the table.
    let found = EveryRecipeTests.seen.filter {
      $0.recipe.id == recipe.id && asks.approved(recipe, $0.context) != nil
    }
    guard let seen = found.first(where: { !$0.context.isNight }) ?? found.first,
      let usual = asks.approved(recipe, seen.context)?.message
    else { return "never" }
    var context = seen.context
    context.snapshot.situation = situation
    if unasked { context.health = .notAsked }
    if recipe.surfaces.contains(.friend), let event = context.event {
      let silent = asks.notification(for: event, context.snapshot) == nil
      if silent, asks.approved(recipe, context) != nil { return "quiet" }
    }
    guard let now = asks.approved(recipe, context)?.message else { return "no" }
    if now.title != usual.title { return "swap" }
    return now.detail == usual.detail ? "·" : "cut"
  }

  @Test func theTableOfWhoSeesWhatIsAsSaved() throws {
    var table = """
      Every message against every situation, one at a time. Made by TopicTests: when it differs the
      test writes it again and fails. Read what changed before committing it.
      · shown   no removed   cut without its second line   swap a fixed sentence instead
      quiet no notification, and there in the app


      """
    let width = 8
    let names = Recipe.all.map(\.id.count).max() ?? 0
    func row(_ first: String, _ cells: [String]) -> String {
      let columns = cells.map { $0.padding(toLength: width, withPad: " ", startingAt: 0) }
      let line = first.padding(toLength: names + 2, withPad: " ", startingAt: 0) + columns.joined()
      return String(line.reversed().drop { $0 == " " }.reversed()) + "\n"
    }
    table += row("", Self.situations.map(\.0))
    for recipe in Recipe.all {
      table += row(
        recipe.id,
        Self.situations.map { Self.cell(recipe, $0.1, unasked: $0.unasked) })
    }
    try Self.compare(table, with: "Situations.txt")
  }

  @Test func theReadmeSaysWhatEachSituationRemoves() throws {
    let start = "<!-- made from the code -->\n"
    let end = "<!-- end -->\n"
    var list = "| Situation | Topics removed |\n| --- | --- |\n"
    for (name, situation, unasked) in Self.situations where !unasked {
      let gone = SafetyCheck.removed(for: situation).map(\.rawValue).sorted()
      var said = gone.isEmpty ? "none" : gone.joined(separator: ", ")
      if situation == .justTheLock {
        said =
          "all but lockTime, lockFault, driving and what they asked for, friends' notes among it"
      }
      if situation == .veryShortNight { said = "none: sleepLength gets the driving warning first" }
      if situation == .healthCaution { said += "; getUp loses its second line" }
      if situation == .troubleSleeping { said += "; goingBack loses its second line" }
      let tonight = SafetyCheck.removed(for: situation, tonightOnly: true).map(\.rawValue).sorted()
      if tonight != gone {
        said += ". With tonightOnly: \(tonight.isEmpty ? "none" : tonight.joined(separator: ", "))"
      }
      list += "| \(situation.code) | \(said) |\n"
    }
    let path = Self.folder.appending(path: "../../README.md").standardized
    let readme = try String(contentsOf: path, encoding: .utf8)
    let before = try #require(readme.range(of: start))
    let after = try #require(readme.range(of: end))
    let made = readme[..<before.upperBound] + list + readme[after.lowerBound...]
    if String(made) != readme {
      try String(made).write(to: path, atomically: true, encoding: .utf8)
    }
    #expect(String(made) == readme, "README.md was rewritten: commit it")
  }

  private static let folder = URL(filePath: #filePath).deletingLastPathComponent()

  private static func compare(_ text: String, with name: String) throws {
    let path = folder.appending(path: name)
    let saved = try? String(contentsOf: path, encoding: .utf8)
    if saved != text { try text.write(to: path, atomically: true, encoding: .utf8) }
    #expect(saved == text, "\(name) was rewritten: read what changed, then commit it")
  }
}

extension Situation {
  /// Its name in the code, for the README.
  fileprivate var code: String {
    let names: [(Situation, String)] = [
      (.justTheLock, "justTheLock"), (.troubleSleeping, "troubleSleeping"),
      (.healthCaution, "healthCaution"), (.newBaby, "newBaby"), (.hardTime, "hardTime"),
      (.ill, "ill"), (.away, "away"), (.shifts, "shifts"), (.somethingBig, "somethingBig"),
      (.ramadan, "ramadan"), (.veryShortNight, "veryShortNight"),
    ]
    return names.first { $0.0 == self }?.1 ?? ""
  }
}
