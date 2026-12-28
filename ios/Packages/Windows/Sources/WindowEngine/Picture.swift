public struct Stop: Hashable, Sendable {
  public var at: Double
  public var tint: Tint
  public var opacity: Double
  public init(_ at: Double, _ tint: Tint, _ opacity: Double = 1) {
    self.at = at
    self.tint = tint
    self.opacity = opacity
  }
}

public enum Paint: Hashable, Sendable {
  case solid(Tint)
  /// Top to bottom of the shape's own bounds.
  case vertical([Stop])
  /// From the middle of the shape's bounds out to their edges.
  case radial([Stop])

  /// Part of the way to another paint of the same shape.
  func turned(to other: Paint, _ share: Double) -> Paint {
    func between(_ a: [Stop], _ b: [Stop]) -> [Stop] {
      zip(a, b).map {
        Stop(
          $0.at, $0.tint.mixed($1.tint, share), $0.opacity + ($1.opacity - $0.opacity) * share)
      }
    }
    switch (self, other) {
    case (.solid(let a), .solid(let b)): return .solid(a.mixed(b, share))
    case (.vertical(let a), .vertical(let b)): return .vertical(between(a, b))
    case (.radial(let a), .radial(let b)): return .radial(between(a, b))
    default: return self
    }
  }
}

/// What an element is, so a test can find it and nothing else needs to.
public enum Role: String, Sendable {
  case sky, land, light, glow, star, moon, living, lamp, ground, words, frame
}

public struct Element: Hashable, Sendable {
  public var role: Role
  public var outline: Outline
  public var paint: Paint
  public var opacity = 1.0
  /// Drawn as a line this wide, not filled.
  public var stroke: Double?
  /// Nothing is drawn outside this.
  public var clip: Box?
  /// Nothing is drawn inside this.
  public var hole: Box?
  /// Takes the place of what's under it and doesn't add to it, for one-color pictures.
  public var replaces = false
  /// Narrow gaps between it and its neighbours are meant.
  public var open = false
  /// The light itself and its glow.
  public var isLight = false
  /// From this share of the way across, it fades to nothing at the right.
  public var fadeRight: Double?

  public init(_ role: Role, _ outline: Outline, _ paint: Paint, opacity: Double = 1) {
    self.role = role
    self.outline = outline
    self.paint = paint
    self.opacity = opacity
  }
}

extension Element {
  var asLight: Element {
    var element = self
    element.isLight = true
    return element
  }
}

/// Which color the words over this picture take. The look decides what each one is.
public enum Ink: String, Sendable { case light, dark, locked }

/// A window at one moment and size, as shapes to draw in order: `below`, then the living thing at
/// whatever time it is, then `above`.
public struct Picture: Sendable {
  public var below: [Element]
  public var living: Living?
  public var above: [Element]
  public var ink: Ink
  /// The color at the bottom edge, for whatever continues under the picture.
  public var ground: Tint
  /// How strong the paper grain is. 0 for none.
  public var grain: Double
  /// The shape of the window itself, for one with a frame. Nothing is drawn outside it.
  public var mask: Outline?

  /// Everything, with the living thing where it is at `seconds` (since 1970).
  public func elements(at seconds: Double) -> [Element] {
    below + (living?.elements(at: seconds) ?? []) + above
  }
}
