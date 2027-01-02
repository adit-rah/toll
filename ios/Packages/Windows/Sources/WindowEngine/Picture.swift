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
}

/// What an element is, so a test can find it and nothing else needs to.
public enum Role: String, Sendable {
  case sky, land, light, glow, star, moon, cloud, bird, living, lamp, ground, words, frame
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
  /// Nothing is drawn inside these.
  public var holes: [Box] = []
  /// Takes the place of what's under it and doesn't add to it, for one-color pictures.
  public var replaces = false
  /// Narrow gaps between it and its neighbours are meant.
  public var open = false
  /// How far off it is, for what moves on its own.
  public var depth = Depth.sky

  public enum Depth: Sendable { case sky, night, light, land }

  public init(_ role: Role, _ outline: Outline, _ paint: Paint, opacity: Double = 1) {
    self.role = role
    self.outline = outline
    self.paint = paint
    self.opacity = opacity
  }
}

extension Element {
  func at(_ depth: Depth) -> Element {
    var element = self
    element.depth = depth
    return element
  }
}

/// Which color the words over this picture take. The look decides what each one is.
public enum Ink: String, Sendable { case light, dark, locked }

/// A window at one moment and size, as shapes to draw in order: `below`, then the living thing at
/// whatever time it is, then `above`.
public struct Picture: Sendable {
  public var below: [Element]
  /// Over the sky and what hangs in it, and behind all of the land.
  public var clouds: [Cloud] = []
  /// In front of the far land, and behind what stands nearest.
  public var passing: [Passing] = []
  public var living: Living?
  public var above: [Element]
  public var ink: Ink
  /// The color at the bottom edge, for whatever continues under the picture.
  public var ground: Tint
  /// How strong the paper grain is. 0 for none.
  public var grain: Double
  /// Where its land meets its sky. A page's words stand further under it on one page than on another.
  public var horizon = 0.0
  /// It has room for what stands nearest, such as a house.
  public var isTall = false
  /// Where the light's top is once all of it is behind the land.
  public var allGone = 0.0
  /// How much of each hour's colors it has, adding up to 1.
  public var hours: [Time: Double] = [:]
  /// The shape of the window itself, for one with a frame. Nothing is drawn outside it.
  public var mask: Outline?

  /// The color of the sky's top edge, for what's over the picture once it stands lower.
  public var skyTop: Tint? {
    guard case .vertical(let stops)? = below.first(where: { $0.role == .sky })?.paint else {
      return nil
    }
    return stops.first?.tint
  }

  /// What stands nearest, and over it the ground a page's words are on.
  public var near: [Element] { above.filter { $0.role != .ground } }
  public var footing: [Element] { above.filter { $0.role == .ground } }

  /// What's behind the small thing that lives in it, with the clouds and birds where they are.
  public func beyond(at seconds: Double) -> [Element] {
    cloudy(at: seconds) + passing.flatMap { $0.elements(at: seconds) }
  }

  public func cloudy(at seconds: Double) -> [Element] {
    below.filter { $0.depth != .land } + clouds.flatMap { $0.elements(at: seconds) }
      + (clouds.isEmpty ? [] : Depths(below).through) + below.filter { $0.depth == .land }
  }

  /// Whether anything in it moves.
  public var isAlive: Bool { living?.moves == true || clouds.contains { $0.moves } }

  /// Everything, with the living thing where it is at `seconds` (since 1970).
  public func elements(at seconds: Double) -> [Element] {
    beyond(at: seconds) + (living?.elements(at: seconds) ?? []) + above
  }
}
