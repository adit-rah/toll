import Foundation

/// One thing that happened, as one line of the file: a time, what it was, and `key=value` pairs.
/// No value may hold a space, so a line can't say more than the pairs it was given. The one
/// exception is `text`, an error as iPhone words it, which comes last and runs to the end.
public struct Entry: Equatable, Sendable {
  public var at: Date
  public var kind: String
  public var fields: [String: String]

  public init(at: Date, kind: String, fields: [String: String] = [:]) {
    self.at = at
    self.kind = kind
    self.fields = fields
  }

  public var line: String {
    var pairs = fields.filter { $0.key != "text" }.sorted { $0.key < $1.key }
      .map { "\($0.key)=\(Self.clean($0.value))" }
    if let text = fields["text"] {
      pairs.append("text=" + text.components(separatedBy: .newlines).joined(separator: " "))
    }
    return ([Self.stamp(at), kind] + pairs).joined(separator: " ")
  }

  public init?(line: String) {
    let halves = line.components(separatedBy: " text=")
    let words = halves[0].components(separatedBy: " ").filter { !$0.isEmpty }
    guard words.count >= 2, let at = Self.date(words[0]) else { return nil }
    var fields: [String: String] = [:]
    for word in words.dropFirst(2) {
      let pair = word.components(separatedBy: "=")
      if pair.count == 2 { fields[pair[0]] = pair[1] }
    }
    if halves.count > 1 { fields["text"] = halves.dropFirst().joined(separator: " text=") }
    self.init(at: at, kind: words[1], fields: fields)
  }

  /// Unreadable lines are skipped, so one torn write can't hide the rest.
  public static func all(in text: String) -> [Entry] {
    text.split(whereSeparator: \.isNewline).compactMap { Entry(line: String($0)) }
      .sorted { $0.at < $1.at }
  }

  public func number(_ key: String) -> Int? { fields[key].flatMap(Int.init) }
  public func flag(_ key: String) -> Bool? { number(key).map { $0 != 0 } }

  /// UTC, so the file doesn't say where in the world the phone is.
  public static func stamp(_ date: Date) -> String { date.formatted(.iso8601) }
  public static func date(_ text: String) -> Date? { try? Date(text, strategy: .iso8601) }

  private static func clean(_ value: String) -> String {
    String(value.map { $0.isWhitespace || $0 == "=" ? "-" : $0 })
  }
}
