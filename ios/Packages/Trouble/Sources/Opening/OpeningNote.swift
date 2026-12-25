import Foundation

/// How the last openings went, in one short line. What can't be read counts as no note, and is written
/// over: it holds nothing of anyone's, and losing it only means one more ordinary opening.
struct OpeningNote: Equatable {
  /// Only openings of the same version count together.
  var build: String
  /// Openings in a row that never got there, before the one this was written by.
  var failed: Int
  /// Someone is opening it, and it isn't there yet. Found by the next opening, it never was.
  var isOpening: Bool
  /// When the newest opening that counts was begun.
  var at: Date?

  static let size = 64
  private static let version = "1"
  private static let mostBuild = 16
  /// More than anyone needs to know, and the line stays short.
  private static let mostFailed = 99

  static func name(_ build: String) -> String {
    String(
      build.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == ".") }.prefix(mostBuild))
  }

  var data: Data {
    let seconds = at.map { Int($0.timeIntervalSince1970) } ?? 0
    let words = [
      Self.version, Self.name(build), "\(min(failed, Self.mostFailed))", isOpening ? "o" : "-",
      "\(seconds)",
    ]
    let line = words.joined(separator: " ") + " "
    return Data(line.padding(toLength: Self.size, withPad: ".", startingAt: 0).utf8)
  }

  init(build: String, failed: Int, isOpening: Bool, at: Date?) {
    self.build = Self.name(build)
    self.failed = failed
    self.isOpening = isOpening
    self.at = at
  }

  init?(_ data: Data) {
    guard let text = String(data: data.prefix(Self.size), encoding: .utf8) else { return nil }
    let words = text.split(separator: " ", omittingEmptySubsequences: false)
    guard words.count >= 5, words[0] == Self.version, let failed = Int(words[2]),
      (0...Self.mostFailed).contains(failed), words[3] == "o" || words[3] == "-",
      let seconds = Int(words[4])
    else { return nil }
    build = String(words[1])
    self.failed = failed
    isOpening = words[3] == "o"
    at = seconds > 0 ? Date(timeIntervalSince1970: TimeInterval(seconds)) : nil
  }
}
