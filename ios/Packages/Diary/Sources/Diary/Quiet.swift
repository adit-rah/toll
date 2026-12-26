import Foundation
import Promises

/// What a step may say. Names that are in the code are said; whatever a person chose, wrote or answered
/// never is.
enum Quiet {
  /// Pages someone reaches by saying something about their health or their life. Neither the page nor
  /// what's tapped on it is named.
  static let hidden: Set<String> = [
    "health-check", "tests-off", "health-signs", "see-a-doctor", "doctor-notes", "how-slept",
    "sleepy-by-day", "ill", "new-baby", "hard-time", "shifts", "something-big", "ramadan",
    "setup-cbt-i", "setup-trouble", "staying-safe",
  ]
  /// Pages whose buttons are the answers.
  static let questions: Set<String> = [
    "something-changed", "leaving-weekdays", "leaving-weekends", "known", "worked-out", "offer",
    "day-28", "week-12", "not-working",
  ]
  static let questionsBegin = ["ask-", "sunday"]
  /// Choices that say nothing about anyone: which way out of the lock.
  static let plainChoices: Set<String> = ["need"]
  /// Commands whose own name would say it.
  private static let toldAsSet: Set<String> = ["plan.notIll", "plan.ramadan"]

  static let hiddenPage = "about-you"

  static func page(_ id: PageID) -> String {
    hidden.contains(id.rawValue) ? hiddenPage : name(id.rawValue)
  }

  static func isAnswered(on page: PageID) -> Bool {
    let id = page.rawValue
    return hidden.contains(id) || questions.contains(id)
      || questionsBegin.contains(where: id.hasPrefix)
  }

  /// A button's name. The part of it that stands for one friend, task or link is a star.
  static func name(_ id: String) -> String {
    // Looking for one is slow, and it doesn't fit in most names.
    let whole = id.utf8.count < 36 ? id : id.replacing(uuid, with: "*")
    let parts = whole.split(separator: "-", omittingEmptySubsequences: false)
      .map { $0.count > longest ? "*" : String($0) }
    let name = parts.joined(separator: "-")
    let isPlain = name.unicodeScalars.allSatisfy { $0.isASCII && $0.value > 32 }
    return isPlain && !name.isEmpty ? name : "*"
  }
  private static let longest = 20
  private static var uuid: Regex<Substring> {
    /[0-9A-Fa-f]{8}-(?:[0-9A-Fa-f]{4}-){3}[0-9A-Fa-f]{12}/
  }

  /// "lock.unlock": the part and the command, with nothing that came with it.
  static func name(_ command: AppCommand) -> String {
    if case .own(let own) = command { return "own.\(name(own.part))" }
    guard let inside = Mirror(reflecting: command).children.first else { return caseName(command) }
    let part = caseName(command)
    let isCommand = ["lock", "plan", "friends", "window", "evening"].contains(part)
    let whole = isCommand ? "\(part).\(caseName(inside.value))" : part
    return toldAsSet.contains(whole) ? "plan.set" : whole
  }

  /// A case's name, and none of what it carries.
  static func caseName(_ value: Any) -> String {
    let mirror = Mirror(reflecting: value)
    guard mirror.displayStyle == .enum else { return "?" }
    return mirror.children.first?.label ?? String(describing: value)
  }
}
