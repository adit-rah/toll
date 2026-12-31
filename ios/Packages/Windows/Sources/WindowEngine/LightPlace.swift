/// The one light of a picture: where it is, how it's drawn, and the air it warms.
struct Lamp {
  var x: Double
  /// The line it goes down behind, there.
  var line: Double
  /// Where its top is, and where its top has to be for all of it to be behind the land.
  var top: Double
  var allGone: Double
}

extension Stage {
  /// By day the light crosses from its morning place to its evening place.
  func lightX(_ light: Placement.Light, _ rule: LightRule) -> Double {
    light == .clock ? morning + (evening - morning) * rule.across : evening
  }

  func lamp(
    _ light: Placement.Light, _ rule: LightRule, spec: WindowSpec, land: Landscape, words: [Box]
  ) -> Lamp {
    let (x, h) = (lightX(light, rule), lightHeight)
    let (left, right) = (x - lightWidth / 2, x + lightWidth / 2)
    let lowest = Skyline.lowest(land.hiding, from: left, to: right) ?? horizon
    var line = lowest
    if isPage {
      let share = light == .clock ? rule.across : 1
      line =
        horizon
        - (spec.morning[1] + (spec.evening[1] - spec.morning[1]) * share) * scale
    }
    let allGone = max(line, lowest)
    // Under words that stand over it, or beside their last line.
    let over = words.filter {
      $0.maxX + Tuning.besideWords > left && $0.x - Tuning.besideWords < right
    }.map(\.maxY).max()
    var top: Double
    switch light {
    case .hanging(let share):
      let high = max(ceiling, min(max(horizon - h * 3.1, ceiling), line - h * 1.25))
      return Lamp(x: x, line: line, top: high + (line - high) * share, allGone: allGone)
    case .standing(let heights):
      top = max(line - heights * h, ceiling)
    case .clock, .none:
      let gone = rule.gone
      top = line - h + gone * h + max(0, gone - 0.55) / 0.45 * (allGone - line)
      if isPage {
        if rule.across > 0, rule.across < 1,
          let high = Skyline.highest(land.hiding, from: left, to: right)
        {
          // Over whatever stands higher on its way across.
          let share = min(1, rule.across * 10, (1 - rule.across) * 10)
          top = min(top, top + (high - 4 - h - top) * share)
        }
        let end = words.map(\.maxY).max() ?? 0
        top = max(top, min(end - 10, line - h * 1.24))
      } else {
        top = max(top, ceiling)
      }
    }
    if isPage, let over { top = max(top, over + Tuning.besideWords) }
    return Lamp(x: x, line: line, top: min(top, allGone), allGone: allGone)
  }

  /// A plain sheet of light, and its glow.
  func drawn(_ lamp: Lamp, _ palette: Palette, daylight: Double, oneColor: Bool) -> [Element] {
    let (w, h) = (lightWidth, lightHeight)
    let face = Element(
      .light,
      .rect(
        Box(x: lamp.x - w / 2, y: lamp.top, width: w, height: h), corner: w * Tuning.lightCorner),
      .solid(oneColor ? .white : palette.face))
    if oneColor { return [face.at(.light)] }
    let strength = 1 - 0.3 * daylight
    let reach = w * Tuning.glowReach
    let glow = Element.round(
      Point(lamp.x, lamp.top + h / 2), rx: reach, ry: reach * 1.12,
      [
        Stop(0, palette.air, 0.46 * strength), Stop(0.16, palette.air, 0.26 * strength),
        Stop(0.42, palette.air, 0.09 * strength), Stop(1, palette.air, 0),
      ])
    return [glow.at(.light), face.at(.light)]
  }

  /// The air behind the far land: a warm band along the skyline, and a round of the light's color.
  func air(_ lamp: Lamp, _ palette: Palette) -> [Element] {
    guard palette.airStrength > 0.001 else { return [] }
    let at = Point(lamp.x, lamp.line)
    return [
      .round(
        Point(at.x, at.y + 6), rx: width * 1.05, ry: width * 0.24,
        Stage.falling(palette.lowAir, palette.airStrength)),
      .round(
        at, rx: width * 0.52, ry: width * 0.40,
        Stage.falling(palette.air, palette.airStrength * 0.8)),
    ]
  }

  /// The same air, thin, over the land.
  func haze(_ lamp: Lamp, _ palette: Palette) -> Element? {
    guard palette.airStrength > 0.001 else { return nil }
    return .round(
      Point(lamp.x, lamp.line), rx: width * 0.58, ry: width * 0.36,
      Stage.falling(palette.air, palette.airStrength * 0.34))
  }

  private static func falling(_ tint: Tint, _ strength: Double) -> [Stop] {
    (0...10).map {
      let left = 1 - Double($0) / 10
      return Stop(Double($0) / 10, tint, strength * left * left)
    }
  }
}

extension Element {
  static func round(_ at: Point, rx: Double, ry: Double, _ stops: [Stop]) -> Element {
    Element(
      .glow, .ellipse(Box(x: at.x - rx, y: at.y - ry, width: rx * 2, height: ry * 2)),
      .radial(stops))
  }
}
