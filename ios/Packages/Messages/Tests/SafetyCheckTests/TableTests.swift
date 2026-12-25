import Foundation
import Promises
import SafetyCheck
import Testing

/// Every kind of message against every situation, one mark for each pair. A new kind or a new
/// situation fails here until its marks are written.
///
/// `y` passes. `-` is removed. `~` passes without the part about it. `!` becomes the driving warning.
struct TableTests {
  private static let situations: [(String, Situation)] = [
    ("justTheLock", .justTheLock), ("troubleSleeping", .troubleSleeping),
    ("healthCaution", .healthCaution), ("newBaby", .newBaby), ("hardTime", .hardTime),
    ("ill", .ill), ("away", .away), ("shifts", .shifts), ("veryShortNight", .veryShortNight),
    ("somethingBig", .somethingBig), ("ramadan", .ramadan),
  ]

  /// Columns in the order above.
  private static let table: [Message.Topic: String] = [
    //               lock trbl hlth baby hard ill  away shft shrt big  ramadan
    .lockFault: "    y    y    y    y    y    y    y    y    y    y    y",
    .lockTime: "     y    y    y    y    y    y    y    y    y    y    y",
    .driving: "      y    y    y    y    y    y    y    y    y    y    y",
    .sleepTimes: "   -    -    y    -    y    y    y    -    y    y    y",
    .sleepLength: "  -    -    y    -    y    y    y    -    !    y    y",
    .comparison: "   -    -    y    -    y    y    y    -    y    y    y",
    .nap: "          -    -    -    -    -    -    -    -    y    -    -",
    .earlierLock: "  -    -    -    -    -    -    -    -    y    -    -",
    .test: "         -    -    -    -    -    -    -    -    y    -    -",
    .planChange: "   -    y    -    -    -    -    -    -    y    -    -",
    .suggestion: "   -    y    y    -    -    -    -    -    y    -    -",
    .question: "     -    y    y    -    -    y    y    -    y    y    y",
    .reminder: "     -    y    y    -    -    y    y    -    y    y    y",
    .health: "       -    y    y    y    y    y    y    y    y    y    y",
    .friends: "      -    y    y    y    y    y    y    y    y    y    y",
    .windows: "      -    y    y    y    y    y    y    y    y    y    y",
    .getUp: "        -    y    ~    y    y    y    y    y    y    y    y",
    .tonightOnly: "  -    y    y    y    y    y    y    y    y    y    y",
    .goingBack: "    -    ~    y    y    y    y    y    y    y    y    y",
    .theyAsked: "    y    y    y    y    y    y    y    y    y    y    y",
  ]

  private static let now = Date(timeIntervalSince1970: 1_798_000_000)

  private func mark(_ topic: Message.Topic, _ situation: Situation) -> String {
    let message = Message(
      id: "x", rank: .plan, title: Phrase("A line"),
      shows: DateInterval(start: Self.now, duration: 60), topics: [topic])
    guard let said = SafetyCheck().check(message, for: situation, at: Self.now)?.message else {
      return "-"
    }
    if said.title == SafetyCheck.drivingWarning { return "!" }
    return said.topics.contains(topic) ? "y" : "~"
  }

  @Test func everyPairIsAsTheTableSays() {
    #expect(Set(Self.table.keys) == Set(Message.Topic.allCases), "a kind with no row")
    for (topic, row) in Self.table {
      let marks = row.split(separator: " ").map(String.init)
      #expect(marks.count == Self.situations.count, "\(topic)")
      for ((name, situation), expected) in zip(Self.situations, marks) {
        #expect(mark(topic, situation) == expected, "\(topic) for \(name)")
      }
    }
  }

  /// "Ask me each day" sets their lock, so it isn't one of the questions a situation stops.
  @Test func whatTheyAskedForComesAsAQuestionOrAReminder() {
    for (name, situation) in Self.situations {
      for kind: Message.Topic in [.question, .reminder] {
        #expect(passes([kind, .theyAsked], situation), "\(kind) for \(name)")
      }
      // Asking doesn't bring back what's about their sleep.
      #expect(
        passes([.question, .theyAsked, .sleepTimes], situation)
          == (mark(.sleepTimes, situation) == "y"), "\(name)")
    }
  }

  @Test func aFriendsNoteReachesJustTheLockAndNothingElseAboutFriendsDoes() {
    #expect(passes([.friends, .theyAsked], .justTheLock))
    #expect(passes([.friends, .windows, .theyAsked], [.justTheLock, .shifts]))
    #expect(!passes([.friends], .justTheLock))
    #expect(!passes([.friends, .suggestion], .justTheLock))
    #expect(!passes([.friends, .reminder], .justTheLock))
  }

  private func passes(_ topics: Set<Message.Topic>, _ situation: Situation) -> Bool {
    let message = Message(
      id: "x", rank: .plan, title: Phrase("A line"),
      shows: DateInterval(start: Self.now, duration: 60), topics: topics)
    return SafetyCheck().check(message, for: situation, at: Self.now) != nil
  }

  /// Read from where situations are declared, as they can't be listed by the code.
  @Test func noSituationIsLeftOutOfTheTable() throws {
    var folder = URL(filePath: #filePath)
    for _ in 0..<4 { folder.deleteLastPathComponent() }
    let source = try String(
      contentsOf: folder.appending(path: "Promises/Sources/Promises/Facts/Situation.swift"),
      encoding: .utf8)
    let declared = source.split(separator: "\n").compactMap { line -> String? in
      let words = line.split(separator: " ")
      guard words.starts(with: ["public", "static", "let"]), line.contains("Situation(rawValue:")
      else { return nil }
      return String(words[3])
    }
    #expect(declared == Self.situations.map(\.0))
  }

  /// Pairs of situations only ever take away more.
  @Test func twoSituationsNeverGiveBackWhatOneTookAway() {
    for topic in Message.Topic.allCases {
      for (first, one) in Self.situations {
        for (second, other) in Self.situations where mark(topic, one) == "-" {
          #expect(mark(topic, one.union(other)) != "y", "\(topic) for \(first) and \(second)")
        }
      }
    }
  }
}
