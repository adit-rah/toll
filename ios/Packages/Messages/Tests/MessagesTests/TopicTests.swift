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
        #expect(message.topics.contains(topic), "\(each.recipe.id) says \(name): \(text)")
      }
    }
  }

  private static let situations: [(String, Situation, unasked: Bool)] = [
    ("justTheLock", .justTheLock, false), ("troubleSleeping", .troubleSleeping, false),
    ("healthCaution", .healthCaution, false), ("healthUnasked", [], true),
    ("newBaby", .newBaby, false), ("hardTime", .hardTime, false), ("ill", .ill, false),
    ("away", .away, false), ("shifts", .shifts, false), ("somethingBig", .somethingBig, false),
    ("ramadan", .ramadan, false), ("veryShortNight", .veryShortNight, false),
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
    if unasked { context.snapshot.facts[.healthAnswered] = nil }
    if recipe.surfaces.contains(.friend), let event = context.event {
      let silent = asks.notification(for: event, context.snapshot) == nil
      if silent, asks.approved(recipe, context) != nil { return "no notification" }
    }
    guard let now = asks.approved(recipe, context)?.message else { return "removed" }
    if now.title != usual.title { return "swapped" }
    return now.detail == usual.detail ? "shown" : "cut"
  }

  @Test func theTableOfWhoSeesWhatIsAsSaved() throws {
    var table = """
      Every message against every situation, one at a time. Made by TopicTests: when it differs the
      test writes it again and fails. Read what changed before committing it.
      shown; removed; swapped (a fixed sentence instead); cut (without its second line).

      """
    for recipe in Recipe.all {
      table += "\n\(recipe.id)\n"
      for (name, situation, unasked) in Self.situations {
        table += "  \(name): \(Self.cell(recipe, situation, unasked: unasked))\n"
      }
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
      if situation == .justTheLock { said = "all but lockTime, lockFault and driving" }
      if situation == .veryShortNight { said = "none: sleepLength gets the driving warning first" }
      if situation == .healthCaution { said += "; getUp loses its second line" }
      list += "| \(name) | \(said) |\n"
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
