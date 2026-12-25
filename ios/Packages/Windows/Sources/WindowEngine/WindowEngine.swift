import Foundation
import Promises

/// Turns a window, a moment and a size into a picture. Pure: the same facts give the same shapes, on
/// any machine. It isn't told who paid for anything.
public struct WindowEngine: Sendable {
  public init() {}

  /// Enough for something slow and far away, and easy on the battery.
  public static var framesPerSecond: Double { Tuning.framesPerSecond }

  public func draw(_ facts: WindowFacts, _ placement: Placement) -> Picture {
    draw(WindowSpec.named(facts.window), facts, placement)
  }

  /// The same, for a window that isn't inside the package.
  public func draw(_ spec: WindowSpec, _ facts: WindowFacts, _ placement: Placement) -> Picture {
    let moment = Moment(now: facts.now, span: facts.span, sky: facts.sky)
    return compose(
      spec, moment, Stage(placement, spec: spec), placement,
      Occasion(
        now: facts.now, span: facts.span, place: facts.sky, moves: facts.moves,
        light: facts.span != nil))
  }

  /// What the clock and the person add to a window's colors and shapes.
  struct Occasion {
    var now: Date
    var span: Span?
    var place: SkyPlace
    var moves: Bool
    var light: Bool
  }

  func compose(
    _ spec: WindowSpec, _ moment: Moment, _ stage: Stage, _ placement: Placement,
    _ occasion: Occasion
  ) -> Picture {
    let palette = Palette(spec, moment)
    let oneColor = placement.style == .oneColor
    var builder = Builder(spec: spec, stage: stage, palette: palette, moment: moment)
    builder.oneColor = oneColor
    builder.snowing = isSnowSeason(occasion.now, occasion.place)

    var behind: [Element] = []
    var living: Living?
    var front: [Element] = []
    var afterLiving = false
    for layer in spec.layers {
      if layer.isAlive {
        if !oneColor {
          living = builder.alive(
            layer, anchor: occasion.span?.lock.timeIntervalSince1970 ?? 0, moves: occasion.moves)
        }
        afterLiving = true
      } else if afterLiving {
        front += builder.elements(layer)
      } else {
        behind += builder.elements(layer)
      }
    }

    // The light goes behind the lowest point of the skyline behind it, whatever the size.
    let skyline =
      Skyline.lowest(
        builder.hiding, from: stage.lightX - stage.lightWidth / 2,
        to: stage.lightX + stage.lightWidth / 2) ?? stage.horizon
    let height = stage.lightHeight
    let high = max(stage.horizon - height * 3.1, stage.ceiling)
    let top = max(stage.ceiling, min(high, skyline - height * 1.25))

    var lamp: [Element] = []
    if occasion.light, !moment.locked {
      let y = top + (skyline - top) * moment.sunk
      lamp = light(
        x: stage.lightX, y: y, stage: stage, palette: palette, moment: moment, oneColor: oneColor)
    }

    var sky: [Element] = []
    var ink = Ink.light
    if !oneColor {
      let choice = Words.choose(
        stage: stage, spec: spec, palette: palette, moment: moment, words: placement.words,
        screen: placement.style == .screen, glow: lamp.first { $0.role == .glow })
      ink = choice.ink
      var all = Element(
        .sky,
        .rect(Box(x: 0, y: 0, width: stage.width, height: stage.horizon + 2), corner: 0),
        .linear(zip(Palette.skyStops, palette.sky).map { Stop($0, $1) }))
      sky.append(all)
      // Under the land, so no size can show a gap.
      all.role = .ground
      all.outline = .rect(
        Box(x: 0, y: stage.horizon + 2, width: stage.width, height: stage.height), corner: 0)
      all.paint = .solid(palette.near)
      sky.append(all)
      if moment.locked, spec.cloudy != true {
        sky += NightSky.elements(
          stage: stage, spec: spec, palette: palette, top: top, skyline: skyline,
          now: occasion.now, span: occasion.span, place: occasion.place, words: placement.words)
      }
      sky += choice.shade
      if moment.locked {
        // The light has gone behind the land; a little is left in the air.
        let rx = stage.width * 0.42
        let ry = stage.width * 0.24
        let y = stage.horizon - (stage.horizon - skyline) * 0.35
        sky.append(
          Element(
            .glow, .ellipse(Box(x: stage.lightX - rx, y: y - ry, width: rx * 2, height: ry * 2)),
            .radial([
              Stop(0, palette.air, 0.2), Stop(0.4, palette.air, 0.07), Stop(1, palette.air, 0),
            ])
          ))
      }
    }
    sky += lamp

    var picture = Picture(
      below: sky + behind, living: living, above: front, ink: ink, ground: palette.near, grain: 0)
    if placement.style == .screen, stage.height >= 600 {
      // The land deepens into the ground the lists and buttons sit on.
      let y = stage.horizon + Tuning.groundBelowHorizon
      let rest = max(1, stage.height - y)
      let fade = min(1, Tuning.groundFade / rest)
      picture.above.append(
        Element(
          .ground, .rect(Box(x: 0, y: y, width: stage.width, height: rest), corner: 0),
          .linear([
            Stop(0, palette.near, 0), Stop(fade, palette.near, 0.95), Stop(1, palette.near, 1),
          ])))
      picture.grain = Tuning.grain
    }
    return picture
  }

  private func light(
    x: Double, y: Double, stage: Stage, palette: Palette, moment: Moment, oneColor: Bool
  ) -> [Element] {
    let (w, h) = (stage.lightWidth, stage.lightHeight)
    let face = Element(
      .light, .rect(Box(x: x - w / 2, y: y, width: w, height: h), corner: w * Tuning.lightCorner),
      .solid(oneColor ? .white : palette.face))
    if oneColor { return [face] }
    let strength = 1 - 0.3 * moment.daylight
    let reach = w * Tuning.glowReach
    let glow = Element(
      .glow,
      .ellipse(
        Box(x: x - reach, y: y + h / 2 - reach * 1.12, width: reach * 2, height: reach * 2.24)),
      .radial([
        Stop(0, palette.air, 0.46 * strength), Stop(0.16, palette.air, 0.26 * strength),
        Stop(0.42, palette.air, 0.09 * strength), Stop(1, palette.air, 0),
      ]))
    return [glow, face]
  }

  /// Snow lies on roofs from December to February, or June to August in the south, where winters
  /// are snowy.
  func isSnowSeason(_ date: Date, _ place: SkyPlace) -> Bool {
    guard place.snowyWinters else { return false }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: place.timeZone) ?? .gmt
    let month = calendar.component(.month, from: date)
    return (place.latitude < 0 ? [6, 7, 8] : [12, 1, 2]).contains(month)
  }
}
