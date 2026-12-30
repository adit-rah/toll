import Diary
import Foundation
import Pages
import Promises
import Proof
import Synchronization

/// A report from "What happened", walked again on the made-up iPhone: the same taps on the same pages,
/// with the same time between them. To make a test of one, paste it:
///
///     @Test func someonesReport() async {
///       let walked = await Replay(#"""…"""#).walk()
///       #expect(walked.differs == nil)
///     }
///
/// `differs` is the first line that went another way here than on their iPhone. When nothing does, the
/// fault is in the app's rules, and what should have been so is written under it.
///
/// What a report leaves out is made up: an answer is the first one on the page, a time is the one the
/// wheel would give next. Steps that began outside the pages, and what the files did, aren't walked.
@MainActor struct Replay {
  struct Step: Equatable {
    var at: Date
    var words: String
  }
  let steps: [Step]
  /// The lock's usual times when the report was taken.
  let hours: UsualHours?

  /// What isn't walked, or only says how something went on their iPhone.
  private static let apart = [
    "file ", "iPhone asked", "ignored ", "from outside", "stood still", "first page after",
  ]
  static func isWalked(_ words: String) -> Bool { !apart.contains(where: words.hasPrefix) }

  init(_ report: String) {
    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.timeZone = TimeZone(identifier: "America/Toronto")
    format.dateFormat = "yyyy-MM-dd HH:mm:ss"
    var steps: [Step] = []
    var (day, hours) = ("", UsualHours?.none)
    for line in report.split(separator: "\n").map(String.init) {
      if line.hasPrefix(Self.usual) {
        hours = Self.hours(line.dropFirst(Self.usual.count))
      } else if line.wholeMatch(of: /\d{4}-\d\d-\d\d/) != nil {
        day = line
      } else if !day.isEmpty, let at = format.date(from: "\(day) \(line.prefix(8))") {
        steps.append(Step(at: at, words: String(line.dropFirst(9))))
      }
    }
    self.steps = steps.filter { Self.isWalked($0.words) }
    self.hours = hours
  }

  private static let usual = "Usual lock, from Sunday: "

  private static func hours(_ text: Substring) -> UsualHours? {
    var hours = UsualHours(byWeekday: [:])
    for (day, words) in zip(1...7, text.split(separator: ", ")) {
      let numbers = words.split { !$0.isNumber }.compactMap { Int($0) }
      guard numbers.count == 4 else { continue }
      hours.byWeekday[day] = .init(
        lock: TimeOfDay(numbers[0], numbers[1]), unlock: TimeOfDay(numbers[2], numbers[3]))
    }
    return hours.byWeekday.isEmpty ? nil : hours
  }

  struct Walked {
    let someone: Someone
    /// The report's lines, and what this walk's own diary said.
    let report: [String]
    let here: [String]

    var differs: String? {
      for index in 0..<max(report.count, here.count) {
        let there = index < report.count ? report[index] : "nothing more"
        let here = index < here.count ? here[index] : "nothing more"
        if there != here { return "step \(index + 1): the report says “\(there)”, here “\(here)”" }
      }
      return nil
    }
  }

  func walk() async -> Walked {
    let someone = Someone()
    guard let first = steps.first else { return Walked(someone: someone, report: [], here: []) }
    let page = steps.first { $0.words.hasPrefix("page ") }
    if page?.words.hasPrefix("page setup") != true { await settle(someone, before: first.at) }
    let clock = Mutex(someone.now)
    let diary = Diary { clock.withLock { $0 } }
    someone.diary = diary
    var before = ""
    for step in steps {
      if step.at > someone.now { someone.wait(until: step.at) }
      clock.withLock { $0 = someone.now }
      // Opening the app brings it to the front.
      if !(before == "app started" && step.words == "came to the front") {
        await take(step.words, someone)
      }
      before = step.words
    }
    return Walked(
      someone: someone, report: steps.map(\.words), here: diary.said.filter(Self.isWalked))
  }

  /// Set up since the noon before, with the lock's times from the report.
  private func settle(_ someone: Someone, before first: Date) async {
    let calendar = someone.iPhone.calendar
    let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: first) ?? first
    someone.now = calendar.date(byAdding: .day, value: -1, to: noon) ?? noon
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    if let hours { _ = await someone.host.carryOut(.send(.lock(.setUsual(hours)))) }
    someone.wait(until: first)
    await someone.front()
  }

  private func take(_ words: String, _ someone: Someone) async {
    let parts = words.split(separator: " ").map(String.init)
    switch words {
    case "app started": await someone.launch()
    case "came to the front": await someone.front()
    case "left the app": await someone.goAway()
    case "way out": someone.leave()
    default: break
    }
    guard parts.count > 1 else { return }
    switch parts[0] {
    case "tab": if let tab = Page.Tab(rawValue: parts[1]) { someone.show(tab) }
    // Something outside the pages led there.
    case "page": if !parts[1].hasPrefix("hidden-") { someone.go(to: PageID(parts[1])) }
    case "tap", "toggle", "choose", "step", "type", "time", "day", "move", "answered":
      let asked = words.split(separator: " on ").dropLast().joined(separator: " on ")
      if let input = someone.controls.first(where: { Self.fits($0, asked, someone) }) {
        await someone.act(input)
      }
    default: break
    }
  }

  /// Whether the diary would say this of it. What's hidden has its number from when it first came up, so
  /// a new number is the first control that had none.
  private static func fits(_ input: PageInput, _ asked: String, _ someone: Someone) -> Bool {
    let said = someone.diary?.wouldSay(.stage(.input(input, on: someone.pageID)))
    return said?.hasPrefix("\(asked) on ") == true
  }
}
