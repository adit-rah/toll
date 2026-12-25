import Foundation

/// The shapes in a window file, written like an SVG path. A point is three words: how far across as
/// a share of the width, then points right of that, then points below the horizon ("b" is the bottom
/// edge). `.33 50 -4` is a third across, 50 points further, 4 above the horizon. Points scale with
/// the picture's size; shares don't need to. M, L, H (across, two words), V (down, one word), C, Q
/// and Z mean what they do in SVG.
struct PathText {
  let width: Double
  let horizon: Double
  let bottom: Double
  let scale: Double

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
      if words.first == "b" {
        words.removeFirst()
        return bottom + 4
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
