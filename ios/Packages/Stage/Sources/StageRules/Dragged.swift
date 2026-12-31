import Foundation

/// Where a page is that a finger drags to the side, in points to the right of its place. The page beside
/// it stands one width to the left of it, so this one number moves both.
public struct Dragged: Sendable, Equatable {
  /// Where it is under a finger, or where it's going once it's let go.
  public private(set) var across = 0.0
  public private(set) var width: Double
  /// Where it was as the finger took it.
  private var taken = 0.0
  private var settles: Settling?

  private struct Settling: Equatable {
    let from: Double
    let to: Double
    let began: Double
    let seconds: Double
  }

  public init(width: Double = 0) { self.width = width }

  /// The page that was beside it, as the page to drag: where that's seen, also on its way in.
  public func beside(at now: Double) -> Dragged {
    var other = Dragged(width: width)
    other.across = seen(at: now) - width
    return other
  }

  /// Where it's seen, also on its way.
  public func seen(at now: Double) -> Double {
    guard let settles else { return across }
    let done = Slide.done((now - settles.began) / settles.seconds)
    return settles.from + (settles.to - settles.from) * done
  }

  /// A finger takes it where it's seen: it never jumps to where it was going.
  public mutating func take(width: Double, at now: Double) {
    (taken, self.width) = (seen(at: now), width)
    (across, settles) = (taken, nil)
  }

  /// `finger` is how far that has gone since.
  public mutating func follow(_ finger: Double) { across = taken + finger }

  public mutating func fallBack(for seconds: Double, at now: Double) {
    go(to: 0, for: seconds, at: now)
  }

  /// All the way off, and the page beside it to its place.
  public mutating func goOff(for seconds: Double, at now: Double) {
    go(to: width, for: seconds, at: now)
  }

  private mutating func go(to place: Double, for seconds: Double, at now: Double) {
    settles = Settling(from: seen(at: now), to: place, began: now, seconds: seconds)
    across = place
  }
}

/// The one curve pages slide by, the same as iPhone is given, so that where one is can be told.
public enum Slide {
  public static let first = (x: 0.2, y: 0.8)
  public static let second = (x: 0.2, y: 1.0)

  /// How much of the way is done after this share of the time.
  public static func done(_ share: Double) -> Double {
    if share <= 0 { return 0 }
    if share >= 1 { return 1 }
    func point(_ a: Double, _ b: Double, _ t: Double) -> Double {
      3 * a * t * (1 - t) * (1 - t) + 3 * b * t * t * (1 - t) + t * t * t
    }
    // The time only goes up along the curve, so halving finds the point.
    var (low, high) = (0.0, 1.0)
    for _ in 0..<30 {
      let middle = (low + high) / 2
      if point(first.x, second.x, middle) < share { low = middle } else { high = middle }
    }
    return point(first.y, second.y, low)
  }
}
