import Foundation
import Promises

/// Turns a window, a moment and a size into a picture. Pure: the same facts give the same shapes, on
/// any machine. It isn't told who paid for anything.
public struct WindowEngine: Sendable {
  public init() {}

  /// Enough for something slow and far away, and easy on the battery.
  public static var framesPerSecond: Double { Tuning.framesPerSecond }

  /// How many points the light goes down between a pull of 0 and of 1, so it can stay under a
  /// finger. 0 when there's no light, or no way down for it.
  public func pullDistance(_ facts: WindowFacts, _ placement: Placement) -> Double {
    func top(_ pull: Double) -> Double? {
      var placement = placement
      placement.pull = pull
      return draw(facts, placement).below.first { $0.role == .light }?.outline.bounds.y
    }
    guard let from = top(0), let to = top(1) else { return 0 }
    return to - from
  }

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
    let snowing = isSnowSeason(occasion.span?.lock ?? occasion.now, occasion.place)
    func landscape(_ size: Double) -> Landscape {
      var smaller = stage
      smaller.scale *= size
      var builder = Builder(spec: spec, stage: smaller, palette: palette, moment: moment)
      builder.oneColor = oneColor
      builder.snowing = snowing
      return Landscape(spec, builder, occasion: occasion, moving: placement.style == .screen)
    }

    // The light goes behind the lowest point of the skyline behind it, whatever the size. If that
    // leaves it no way down under the words, the land is drawn smaller.
    let height = stage.lightHeight
    let path = height * Tuning.leastPath
    var land = landscape(1)
    for size in Tuning.landSizes.dropFirst() where land.skyline(stage) - stage.ceiling < path {
      land = landscape(size)
    }
    Slots.fill(
      &land.behind, &land.front, hiding: &land.hiding, width: stage.width, floor: stage.horizon)
    let skyline = land.skyline(stage)
    let room = skyline - stage.ceiling >= path
    let high = max(stage.horizon - height * 3.1, stage.ceiling)
    let top =
      room
      ? max(stage.ceiling, min(high, skyline - height * 1.25))
      // No way down: it stands in what free sky there is, and dims.
      : max(8, placement.clearTop, min(stage.ceiling, skyline - height))

    var lamp: [Element] = []
    if occasion.light, !moment.locked {
      let sunk = moment.sunk + (1 - moment.sunk) * placement.pull.clamped()
      var y: Double? = room ? top + (skyline - top) * sunk : top
      if placement.style == .widget || !placement.buttons.isEmpty {
        y = y.flatMap {
          ClearRoom.lightTop($0, stage: stage, placement: placement)
        }
      }
      lamp =
        y.map {
          light(
            x: stage.lightX, y: $0, stage: stage, palette: palette, moment: moment,
            oneColor: oneColor)
        } ?? []
      if !room {
        let strength = 1 - (1 - Tuning.dimmest) * sunk
        for i in lamp.indices { lamp[i].opacity *= strength }
      }
    }

    var sky: [Element] = []
    var ink = Ink.light
    if !oneColor {
      let choice = Words.choose(
        stage: stage, spec: spec, palette: palette, moment: moment, words: placement.words,
        screen: placement.style == .screen, glow: lamp.first { $0.role == .glow })
      ink = choice.ink
      // Around a world seen from above, the sky goes on down past its edges.
      let around = spec.layers.contains { $0.kind == .globe }
      let fall = stage.horizon + 2
      let depth = around ? max(fall, stage.height) : fall
      var all = Element(
        .sky, .rect(Box(x: 0, y: 0, width: stage.width, height: depth), corner: 0),
        .vertical(zip(Palette.skyStops, palette.sky).map { Stop($0 * fall / depth, $1) }))
      sky.append(all)
      if !around {
        // Under the land, so no size can show a gap.
        all.role = .ground
        all.outline = .rect(
          Box(x: 0, y: fall, width: stage.width, height: stage.height), corner: 0)
        all.paint = .solid(palette.near)
        sky.append(all)
      }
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
    sky += land.beyond + lamp

    var picture = Picture(
      below: sky + land.behind, living: land.living, above: land.front, ink: ink,
      ground: palette.near, grain: 0)
    if placement.style == .screen, stage.height >= 600 {
      // The land deepens into the ground the lists and buttons sit on.
      let y = stage.horizon + Tuning.groundBelowHorizon
      let rest = max(1, stage.height - y)
      let fade = min(1, Tuning.groundFade / rest)
      picture.above.append(
        Element(
          .ground, .rect(Box(x: 0, y: y, width: stage.width, height: rest), corner: 0),
          .vertical([
            Stop(0, palette.near, 0), Stop(fade, palette.near, 0.95), Stop(1, palette.near, 1),
          ])))
      picture.grain = Tuning.grain
    }
    return ClearRoom.keep(picture, stage: stage, placement: placement)
  }

  private func light(
    x: Double, y: Double, stage: Stage, palette: Palette, moment: Moment, oneColor: Bool
  ) -> [Element] {
    let (w, h) = (stage.lightWidth, stage.lightHeight)
    let face = Element(
      .light, .rect(Box(x: x - w / 2, y: y, width: w, height: h), corner: w * Tuning.lightCorner),
      .solid(oneColor ? .white : palette.face))
    if oneColor { return [face.asLight] }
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
    return [glow.asLight, face.asLight]
  }

  /// Snow lies on roofs from December to February, or June to August in the south, where winters
  /// are snowy. A night keeps the month its evening started in, so none arrives at midnight.
  func isSnowSeason(_ date: Date, _ place: SkyPlace) -> Bool {
    guard place.snowyWinters else { return false }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: place.timeZone) ?? .gmt
    let month = Night(containing: date, in: calendar).month
    return (place.latitude < 0 ? [6, 7, 8] : [12, 1, 2]).contains(month)
  }
}
