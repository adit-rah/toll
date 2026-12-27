import Foundation
import Promises

/// What a step may say. An id is written as it is only when it's on a list in `Quiet+Known`; any other
/// is "hidden-1", "hidden-2" and so on. So something new is hidden until someone has looked at it.
enum Quiet {
  /// Pages whose buttons are the answers.
  static let questions: Set<String> = [
    "something-changed", "leaving-weekdays", "leaving-weekends", "known", "worked-out", "offer",
    "day-28", "week-12",
  ]
  static let questionsBegin = ["ask-", "sunday"]
  /// Choices that say nothing about anyone: which way out of the lock.
  static let plainChoices: Set<String> = ["need"]

  static func isAnswered(on page: PageID) -> Bool {
    let id = page.rawValue
    return questions.contains(id) || questionsBegin.contains(where: id.hasPrefix)
  }

  /// "lock.unlock": the part and the command, with nothing that came with it. Only for `Names`.
  static func id(_ command: AppCommand) -> String {
    if case .own(let own) = command { return "own.\(own.part)" }
    guard let inside = Mirror(reflecting: command).children.first else { return caseName(command) }
    let part = caseName(command)
    let isCommand = ["lock", "plan", "friends", "window", "evening"].contains(part)
    return isCommand ? "\(part).\(caseName(inside.value))" : part
  }

  /// A case's name, and none of what it carries.
  static func caseName(_ value: Any) -> String {
    let mirror = Mirror(reflecting: value)
    guard mirror.displayStyle == .enum else { return "?" }
    return mirror.children.first?.label ?? String(describing: value)
  }
}

/// The numbers of what's hidden in one run of the app. The same thing has the same number for as long as
/// the app runs, and which thing it is stays in memory.
struct Names: Sendable {
  static let hidden = "hidden-"
  private var numbers: [String: Int] = [:]

  private mutating func name(_ id: String, _ known: Set<String>, _ kind: String) -> String {
    if known.contains(id) { return id }
    let key = "\(kind) \(id)"
    let number = numbers[key] ?? numbers.count + 1
    numbers[key] = number
    return "\(Self.hidden)\(number)"
  }

  mutating func page(_ page: PageID) -> String { name(page.rawValue, Quiet.pages, "page") }

  /// On a hidden page every button is: "yes" there would say as much as the page's name. It's another
  /// number than the same button has elsewhere.
  mutating func control(_ id: String, on page: PageID) -> String {
    guard Quiet.pages.contains(page.rawValue) else { return name(id, [], page.rawValue) }
    return name(id, Quiet.controls, "control")
  }

  mutating func command(_ command: AppCommand) -> String {
    name(Quiet.id(command), Quiet.commands, "command")
  }
  mutating func shared(_ shared: Shared) -> String {
    name(Quiet.caseName(shared), Quiet.shared, "shared")
  }
  mutating func question(_ question: SystemQuestion) -> String {
    name(question.rawValue, Quiet.system, "question")
  }
  mutating func file(_ id: String) -> String { name(id, Quiet.files, "file") }
}

/// One count for a whole report, in the order things come up in it. Each run counts for itself, and which
/// of its things another run had too isn't kept, so between runs the same one has two numbers.
struct Count {
  private var numbers: [String: Int] = [:]

  mutating func again(_ words: String, run: Int) -> String {
    guard words.contains(Names.hidden) else { return words }
    return words.split(separator: " ", omittingEmptySubsequences: false).map { word in
      guard word.hasPrefix(Names.hidden) else { return String(word) }
      let rest = word.dropFirst(Names.hidden.count)
      let digits = rest.prefix(while: \.isNumber)
      let number = numbers["\(run) \(digits)"] ?? numbers.count + 1
      numbers["\(run) \(digits)"] = number
      return "\(Names.hidden)\(number)\(rest.dropFirst(digits.count))"
    }.joined(separator: " ")
  }
}
