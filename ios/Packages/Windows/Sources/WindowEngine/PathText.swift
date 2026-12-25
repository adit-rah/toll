import Foundation

/// The shapes in a window file, written like an SVG path. A point is three words: how far across as
/// a share of the width, then points right of that, then points below the horizon ("b" is the bottom
/// edge). `.33 50 -4` is a third across, 50 points further, 4 above the horizon. Points scale with
/// the picture's size; shares don't need to. M, L, H (across, two words), V (down, one word), C, Q
/// and Z mean what they do in SVG.
/// Instead of the third word, "b" is the bottom edge, "b-96" that far above it and "t34" that far
/// below the top.
struct PathText {
  let width: Double
  let horizon: Double
  let bottom: Double
  let scale: Double

  /// Points written three words each, one after another.
  func points(_ text: String) -> [Point] {
    let words = text.split(separator: " ")
    return stride(from: 0, to: words.count - 2, by: 3).flatMap { i in
      steps("M \(words[i]) \(words[i + 1]) \(words[i + 2])").compactMap {
        if case .move(let p) = $0 { p } else { nil }
      }
    }
  }

  /// Empty when the text can't be read to its end.
  func steps(_ text: String) -> [Step] { read(text) ?? [] }

  /// Nil for a word that isn't a command or a number, or a command with numbers missing.
  func read(_ text: String) -> [Step]? {
    var words = text.split(separator: " ").map(String.init)[...]
    var out: [Step] = []
    var at = Point(0, 0)
    var broken = false
    func number() -> Double {
      guard let value = words.popFirst().flatMap(Double.init), value.isFinite else {
        broken = true
        return 0
      }
      return value
    }
    func across() -> Double { number() * width + number() * scale }
    func down() -> Double {
      // "b" is just past the bottom edge, "b-96" so far up from it, "t34" so far down from the top.
      if let word = words.first, word.hasPrefix("b") || word.hasPrefix("t") {
        words.removeFirst()
        let rest = word.dropFirst()
        if rest.isEmpty, word == "b" { return bottom + 4 }
        guard let value = Double(rest), value.isFinite else {
          broken = true
          return 0
        }
        return (word.hasPrefix("b") ? bottom : 0) + value * scale
      }
      return horizon + number() * scale
    }
    func point() -> Point {
      let x = across()
      return Point(x, down())
    }
    while let command = words.popFirst() {
      switch command {
      case "M":
        at = point()
        out.append(.move(at))
      case "L":
        at = point()
        out.append(.line(at))
      case "H":
        at = Point(across(), at.y)
        out.append(.line(at))
      case "V":
        at = Point(at.x, down())
        out.append(.line(at))
      case "C":
        let (a, b) = (point(), point())
        at = point()
        out.append(.curve(a, b, at))
      case "Q":
        let (q, end) = (point(), point())
        out.append(
          .curve(
            Point(at.x + (q.x - at.x) * 2 / 3, at.y + (q.y - at.y) * 2 / 3),
            Point(end.x + (q.x - end.x) * 2 / 3, end.y + (q.y - end.y) * 2 / 3), end))
        at = end
      case "Z": out.append(.close)
      default: return nil
      }
    }
    return broken ? nil : out
  }
}
