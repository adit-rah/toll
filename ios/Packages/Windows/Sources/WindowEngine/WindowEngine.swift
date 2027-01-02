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
    let moment =
      placement.night
      ? Moment(.lock)
      : placement.evening.map(Moment.init(evening:))
        ?? Moment(now: facts.now, span: facts.span, sky: facts.sky)
    return compose(
      spec, moment, Stage(placement, spec: spec), placement,
      Occasion(
        now: facts.now, span: facts.span, place: facts.sky, moves: facts.moves,
        light: facts.span != nil || placement.light.isFixed, seed: facts.seed))
  }

  /// Where its land would meet its sky. The hour doesn't move it.
  public func horizon(_ window: WindowID, _ placement: Placement) -> Double {
    Stage(placement, spec: WindowSpec.named(window)).horizon
  }

  /// What the clock and the person add to a window's colors and shapes.
  struct Occasion {
    var now: Date
    var span: Span?
    var place: SkyPlace
    var moves: Bool
    var light: Bool
    var seed = 0
  }

  func compose(
    _ spec: WindowSpec, _ moment: Moment, _ stage: Stage, _ placement: Placement,
    _ occasion: Occasion
  ) -> Picture {
    var palette = Palette(spec, moment)
    let oneColor = placement.style == .oneColor
    let lit = occasion.light && !moment.locked && placement.light != .none
    let words = placement.words
    if stage.isPage, let end = words.map(\.maxY).max() {
      palette.keepLow(
        under: (end + 6) / stage.horizon,
        contrast: spec.contrast ?? Tuning.skyContrast, daylight: moment.daylight)
    }

    var builder = Builder(spec: spec, stage: stage, palette: palette, moment: moment)
    builder.oneColor = oneColor
    builder.snowing = isSnowSeason(occasion.span?.lock ?? occasion.now, occasion.place)
    builder.lightX = stage.lightX(placement.light, moment.light)
    builder.lit = lit
    builder.wordsEnd = words.map(\.maxY).max()
    var land = Landscape(spec, builder, occasion: occasion, moving: placement.style == .screen)
    Slots.fill(
      &land.behind, &land.front, hiding: &land.hiding, width: stage.width, floor: stage.horizon)

    // Without a light it's only asked where the line is.
    let lamp = stage.lamp(
      lit ? placement.light : .clock, lit ? moment.light : .standing, spec: spec, land: land,
      words: words)
    var light: [Element] = []
    if lit {
      var place: Lamp? = lamp
      if !stage.isPage {
        place = ClearRoom.lightTop(lamp.top, x: lamp.x, stage: stage, placement: placement).map {
          var lamp = lamp
          lamp.top = $0
          return lamp
        }
      }
      light =
        place.map {
          stage.drawn($0, palette, daylight: moment.daylight, oneColor: oneColor)
        } ?? []
    }

    var sky: [Element] = []
    if !oneColor {
      sky = backdrop(spec, palette, stage)
      if lit, stage.isPage { sky += stage.air(lamp, palette) }
      if moment.locked, spec.cloudy != true {
        sky += NightSky.elements(
          stage: stage, spec: spec, line: lamp.line, now: occasion.now,
          span: occasion.span, place: occasion.place, words: words,
          clearOfWords: placement.lightMargin != nil
        ).map { $0.at(.night) }
      }
      let left = Tuning.nightAir * (1 - moment.light.air)
      if stage.isPage, occasion.light, placement.light != .none, left > 0 {
        // The light has gone behind the land; a little is left in the air.
        let glow = Tint(Tuning.nightGlow)
        sky.append(
          .round(
            Point(lamp.x, stage.horizon - (stage.horizon - lamp.line) * 0.35),
            rx: stage.width * 0.42, ry: stage.width * 0.24,
            [Stop(0, glow, left), Stop(0.4, glow, left * 0.35), Stop(1, glow, 0)]))
      }
    }
    let choice = Words.choose(sky + light, moment: moment, words: words, stage: stage)
    if !oneColor { sky += choice.shade }

    var picture = Picture(
      below: sky + land.beyond + light + land.behind.map { $0.at(.land) }, living: land.living,
      above: land.front,
      ink: oneColor ? .light : choice.ink, ground: palette.ground, grain: 0)
    picture.clouds = builder.clouds(
      sky + light, words: words, ink: Words.color(choice.ink),
      moves: occasion.moves && placement.style == .screen,
      seed: occasion.seed)
    picture.passing = builder.passing(
      moves: occasion.moves && placement.style == .screen, seed: occasion.seed)
    (picture.horizon, picture.isTall) = (stage.horizon, stage.tall)
    picture.allGone = lamp.allGone
    picture.hours = moment.weights
    if stage.isPage {
      if lit { picture.above += stage.haze(lamp, palette).map { [$0] } ?? [] }
      if let ground = ground(spec, palette, stage, moment) { picture.above.append(ground) }
      if stage.fade != nil { picture.grain = Tuning.grain }
    }
    return ClearRoom.keep(picture, stage: stage, placement: placement)
  }

  private func backdrop(_ spec: WindowSpec, _ palette: Palette, _ stage: Stage) -> [Element] {
    // Around a world seen from above, the sky goes on down past its edges.
    let around = spec.layers.contains { $0.kind == .globe }
    let depth = around ? stage.height : stage.horizon + 2
    var all = Element(
      .sky, .rect(Box(x: 0, y: 0, width: stage.width, height: depth), corner: 0),
      .vertical(zip(palette.skyStops, palette.sky).map { Stop($0, $1) }))
    if around { return [all] }
    let sky = all
    // Under the land, so no size can show a gap.
    all.role = .ground
    all.outline = .rect(
      Box(x: 0, y: depth, width: stage.width, height: stage.height), corner: 0)
    all.paint = .solid(palette.near)
    return [sky, all]
  }

  /// The near land turns into the ground the page's words stand on. Pale land takes longer to.
  private func ground(
    _ spec: WindowSpec, _ palette: Palette, _ stage: Stage, _ moment: Moment
  ) -> Element? {
    guard var (from, over) = stage.fade else { return nil }
    if stage.home, let soft = spec.soft {
      let more = soft[0] + (soft[1] - soft[0]) * moment.daylight
      (from, over) = (from - more, over + more)
    }
    let rest = max(1, stage.height - from)
    return Element(
      .ground, .rect(Box(x: 0, y: from, width: stage.width, height: rest), corner: 0),
      .vertical([
        Stop(0, palette.ground, 0), Stop(min(1, over / rest), palette.ground),
        Stop(1, palette.ground),
      ]))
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
