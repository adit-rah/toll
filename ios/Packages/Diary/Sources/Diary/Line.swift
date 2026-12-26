import Foundation

/// One line of the diary: when, and what, in words made from names in the code.
struct Line: Sendable, Equatable {
  let at: Date
  var words: String
  /// The app was asked for something and hasn't answered.
  var isOpen = false

  var said: String { isOpen ? "\(words): not finished" : words }
}

/// In the file a line is a 2, its time, its number in this run and its words. It ends with a sign, and one
/// without it was cut short, as when the app stops half-way. It begins with the new line, so whatever
/// comes after a half one is whole. Lines from before the 2 could name what's hidden now, and are left out.
extension Line {
  private static let (done, open): (Character, Character) = (";", "?")

  func written(_ token: Int) -> Data {
    let words = String(words.map { [Self.done, Self.open, "\n"].contains($0) ? "," : $0 })
    let time = Int((at.timeIntervalSince1970 * 1000).rounded())
    return Data("\n2 \(time) \(token) \(words)\(isOpen ? Self.open : Self.done)".utf8)
  }

  /// What was asked and what came of it are two lines with one number, and one here.
  static func read(_ data: Data) -> [Line] {
    var lines: [Line] = []
    var waiting: [Int: Int] = [:]
    for text in String(decoding: data, as: UTF8.self).split(separator: "\n") {
      let parts = text.dropLast().split(separator: " ", maxSplits: 3)
      guard let end = text.last, end == done || end == open, parts.count == 4,
        parts[0] == "2", let time = Int(parts[1]), let token = Int(parts[2])
      else { continue }
      let line = Line(
        at: Date(timeIntervalSince1970: Double(time) / 1000), words: String(parts[3]),
        isOpen: end == open)
      // Numbers begin again with each run.
      if line.words == Step.startedWords { waiting = [:] }
      if let index = waiting.removeValue(forKey: token) {
        lines[index] = line
        continue
      }
      if line.isOpen { waiting[token] = lines.count }
      lines.append(line)
    }
    return lines
  }
}

/// The app from its start until it stopped, whatever stopped it.
struct Run: Equatable {
  var lines: [Line] = []

  static func all(in lines: [Line]) -> [Run] {
    var runs: [Run] = []
    for line in lines {
      if runs.isEmpty || line.words == Step.startedWords { runs.append(Run()) }
      runs[runs.count - 1].lines.append(line)
    }
    return runs
  }

  /// The same lines, with what's hidden counted once for all of them.
  static func counted(_ lines: [Line]) -> [Line] {
    var count = Count()
    return all(in: lines, &count).flatMap(\.lines)
  }

  static func all(in lines: [Line], _ count: inout Count) -> [Run] {
    all(in: lines).enumerated().map { index, run in
      Run(
        lines: run.lines.map { line in
          var line = line
          line.words = count.again(line.words, run: index)
          return line
        })
    }
  }

  /// How one that's over ended, when it wasn't by someone leaving. Which of them it was nobody can tell.
  var ending: String? {
    let marks = [Step.startedWords, Step.frontWords, Step.leftWords]
    switch lines.last(where: { marks.contains($0.words) })?.words {
    case Step.leftWords: return nil
    case Step.startedWords:
      return "ended before it came to the front: opened behind by iPhone, a crash or a freeze"
    default: return "ended without leaving: closed by iPhone, a crash or a freeze"
    }
  }
}
