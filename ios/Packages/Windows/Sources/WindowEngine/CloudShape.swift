import Foundation

/// What a cloud looks like: heaps on a flat base when it's near, a few long streaks when it's far off.
enum CloudShape {
  /// Round heaps, highest somewhere near the middle, in one shape from `x` along `base`.
  static func heaps(x: Double, base: Double, width: Double, high: Double, _ dice: inout Chances)
    -> [Step]
  {
    let count = Int((width / high * 2.6).rounded()).clamped(5, 11)
    let peak = dice.roll() < 0.5 ? dice.between(0.26, 0.42) : dice.between(0.58, 0.74)
    var steps = body(x: x, base: base, width: width, high: high * 0.42)
    for i in 0..<count {
      let share = (Double(i) + dice.between(0.3, 0.7)) / Double(count)
      // Up to the highest and down again, in heaps that are never quite alike.
      let rise = share < peak ? share / peak : (1 - share) / (1 - peak)
      let tall = high * (0.30 + 0.70 * pow(rise, 0.75)) * dice.between(0.80, 1)
      let r = min(tall * 0.62, high * dice.between(0.26, 0.40))
      let middle = x + r + share * (width - 2 * r)
      steps += Land.circle(Point(middle, base - tall + r), rx: r * 1.12, ry: r)
      // And what it stands on, so nothing shows between two.
      steps += Land.circle(
        Point(middle, base - tall * 0.34), rx: r * 1.25, ry: max(r * 0.5, tall * 0.34))
    }
    return steps
  }

  /// Long thin pieces with pointed ends, one over the other.
  static func streaks(x: Double, base: Double, width: Double, high: Double, _ dice: inout Chances)
    -> [Step]
  {
    let count = 5
    return (0..<count).flatMap { i -> [Step] in
      let share = Double(i) / Double(count - 1)
      // The longest is in the middle.
      let long = width * (1 - 0.95 * abs(share - 0.55)) * dice.between(0.62, 0.95)
      let thick = high * dice.between(0.20, 0.34)
      let left = x + (width - long) * dice.roll()
      return lens(x: left, y: base - high * (0.12 + 0.76 * share), width: long, high: thick, &dice)
    }
  }

  private static func body(x: Double, base: Double, width: Double, high: Double) -> [Step] {
    let (left, right, top) = (x + width * 0.04, x + width * 0.96, base - high)
    return [
      .move(Point(left, base)),
      .curve(
        Point(left, top + high * 0.3), Point(left + width * 0.14, top),
        Point(left + width * 0.3, top)),
      .line(Point(right - width * 0.3, top)),
      .curve(
        Point(right - width * 0.14, top), Point(right, top + high * 0.3), Point(right, base)),
      .close,
    ]
  }

  /// Fuller above than below, and fullest where the dice say.
  private static func lens(
    x: Double, y: Double, width: Double, high: Double, _ dice: inout Chances
  ) -> [Step] {
    let full = dice.between(0.32, 0.62) * width
    return [
      .move(Point(x, y)),
      .curve(
        Point(x + full * 0.45, y - high * 0.1), Point(x + full * 0.6, y - high * 0.7),
        Point(x + full, y - high * 0.7)),
      .curve(
        Point(x + full + (width - full) * 0.4, y - high * 0.7),
        Point(x + full + (width - full) * 0.6, y - high * 0.05), Point(x + width, y)),
      .curve(
        Point(x + width * 0.7, y + high * 0.3), Point(x + width * 0.3, y + high * 0.3), Point(x, y)),
      .close,
    ]
  }
}

extension Int {
  fileprivate func clamped(_ low: Int, _ high: Int) -> Int { Swift.min(Swift.max(self, low), high) }
}
