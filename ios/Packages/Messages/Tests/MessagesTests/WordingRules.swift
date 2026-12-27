import Foundation

/// What a script can check about a sentence. The full wording check replaces the body of
/// `problems`; every message of every recipe already goes through it.
enum Wording {
  enum Kind {
    case title, detail, button
    var longest: Int {
      switch self {
      case .title: 44
      case .detail: 150
      case .button: 36
      }
    }
  }

  private static let banned = [
    "online", "last seen", "estimate", "streak", "score", "hunch", "nudge", "sync",
  ]

  static func problems(_ text: String, as kind: Kind) -> [String] {
    var found: [String] = []
    if text.isEmpty { found.append("empty") }
    if text.count > kind.longest { found.append("too long") }
    let lower = text.lowercased()
    for word in banned where lower.contains(word) { found.append("banned word \(word)") }
    if text.firstMatch(of: /\d:\d\d(?!\d| (am|pm))/) != nil {
      found.append("time without am or pm")
    }
    // A time is one thing; any other number needs a word after it that says what it counts.
    // "Day 6 of 10" says it before, so it's one thing too.
    let rest = text.replacing(/\d+:\d\d/, with: "").replacing(/\bDay \d+ of \d+\b/, with: "")
    let units = /\d+(?!\d| (h\b|min|minute|hour|day|night|week|app|am\b|pm\b|[A-Z][a-z]+days))/
    if rest.firstMatch(of: units) != nil { found.append("bare number") }
    // Only their own buttons say "I".
    if kind != .button, text.firstMatch(of: /\bI\b/) != nil { found.append("says I") }
    return found
  }

  /// A line that could be false an hour after it was drawn.
  static func goesStale(_ title: String) -> Bool {
    title.firstMatch(of: /\bin \d+ |\bleft\b|\bright now\b|\bjust\b|\bago\b/) != nil
  }
}
