import Foundation
import Promises

/// What words need to be read at one place on a window.
public struct WordsAnswer: Sendable, Equatable {
  public var ink: Ink
  /// How well that ink reads on the picture as it stands: 4.5 passes for small words, 3 for words
  /// of 24 points and up.
  public var contrast: Double
  /// The darkening behind the words that brings small ones to 4.5, or lightening for dark words.
  /// Zero when none is needed.
  public var scrim: Double
  /// Words that end above this height pass without a scrim. Nil when even the first line fails.
  public var clearTo: Double?
}

extension WindowEngine {
  /// Which ink words take over this box, and whether they need help. The box may be in the sky or
  /// down on the land. It looks at everything that's drawn there but the small moving thing. The
  /// placement is the one the picture is drawn with: its `words` are only those over the sky. A
  /// picture drawn with this box among them already carries the scrim it needs.
  public func words(_ box: Box, _ facts: WindowFacts, _ placement: Placement) -> WordsAnswer {
    words(box, WindowSpec.named(facts.window), facts, placement)
  }

  public func words(
    _ box: Box, _ spec: WindowSpec, _ facts: WindowFacts, _ placement: Placement
  ) -> WordsAnswer {
    let picture = draw(spec, facts, placement)
    // Stars and the moon keep out of the words by themselves, and the engine's own shade is what's
    // being asked about.
    let drawn = (picture.below + picture.above).filter {
      ![.words, .star, .moon].contains($0.role) && $0.stroke == nil
    }
    // A path is walked to find its bounds, so once for each, not once for each point.
    let boxed = drawn.map { (element: $0, box: $0.outline.bounds) }
    let rows = (0...8).map { box.y + box.height * Double($0) / 8 }
    let behind = rows.map { y in
      (0...6).map { x in
        let p = Point(box.x + box.width * Double(x) / 6, y)
        return boxed.reduce(Tint.black) { $1.element.over($0, at: p, in: $1.box) }
      }
    }
    let all = behind.flatMap { $0 }

    func worst(_ ink: Tint, _ colors: [Tint], _ shade: Double, _ away: Tint) -> Double {
      colors.map { ink.contrast(with: $0.mixed(away, shade)) }.min() ?? 21
    }
    let light = Tint(picture.ink == .locked ? Tuning.wordsLocked : Tuning.wordsLight)
    let dark = Tint(Tuning.wordsDark)
    let lightWins =
      picture.ink == .locked || worst(light, all, 0, .black) >= worst(dark, all, 0, .black)
    let (color, away) = lightWins ? (light, Tint.black) : (dark, Tint.white)
    var scrim = 0.0
    while scrim < 1, worst(color, all, scrim, away) < Tuning.contrast { scrim += 0.01 }
    var clearTo: Double?
    for (y, row) in zip(rows, behind) {
      if worst(color, row, 0, away) < Tuning.contrast { break }
      clearTo = y
    }
    return WordsAnswer(
      ink: picture.ink == .locked ? .locked : lightWins ? .light : .dark,
      contrast: worst(color, all, 0, away), scrim: min(1, scrim), clearTo: clearTo)
  }
}

extension Element {
  /// The color at a point once this is painted over `under`.
  func over(_ under: Tint, at p: Point) -> Tint {
    over(under, at: p, in: outline.bounds)
  }

  func over(_ under: Tint, at p: Point, in box: Box) -> Tint {
    guard p.x >= box.x, p.x <= box.maxX, p.y >= box.y, p.y <= box.maxY, box.width > 0,
      box.height > 0
    else { return under }
    if let hole, p.x >= hole.x, p.x <= hole.maxX, p.y >= hole.y, p.y <= hole.maxY { return under }
    if let clip, !(p.x >= clip.x && p.x <= clip.maxX && p.y >= clip.y && p.y <= clip.maxY) {
      return under
    }
    var strength = opacity
    if let fade = fadeRight {
      strength *= 1 - (((p.x - box.x) / box.width - fade) / (1 - fade)).clamped()
    }
    if case .radial = paint {
      let (tint, alpha) = wash(at: p)
      return under.mixed(tint, alpha)
    }
    var winding = 0
    for (a, b) in outline.edges() where (a.y <= p.y) != (b.y <= p.y) {
      if a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x) > p.x { winding += b.y > a.y ? 1 : -1 }
    }
    guard winding != 0 else { return under }
    switch paint {
    case .solid(let tint): return under.mixed(tint, strength)
    case .radial: return under
    case .vertical(let stops):
      let share = (p.y - box.y) / box.height
      let i = stops.firstIndex { $0.at >= share } ?? stops.count - 1
      let (a, b) = (stops[max(0, i - 1)], stops[i])
      let t = b.at > a.at ? ((share - a.at) / (b.at - a.at)).clamped() : 1
      return under.mixed(
        a.tint.mixed(b.tint, t), strength * (a.opacity + (b.opacity - a.opacity) * t))
    }
  }
}
