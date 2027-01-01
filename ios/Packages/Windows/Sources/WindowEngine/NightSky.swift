import Foundation
import Promises

/// Tonight's real sky, drawn after the lock: the stars where they stand, and tonight's moon where
/// the light was.
enum NightSky {
  struct Placed {
    var x: Double
    var y: Double
    var radius: Double
    var opacity: Double
  }

  /// The window looks south in the north half of the world and north in the south half.
  static func brightStars(
    stage: Stage, clear: Double, latitude: Double, longitude: Double, date: Date
  ) -> [Placed] {
    let day = Sky.julianDay(date)
    let facing = latitude < 0 ? 0.0 : 180.0
    // Where the words leave little sky, only what stands low is seen, and not all of it smaller.
    let perDegree = max(
      (stage.horizon - clear) / Tuning.highestStar, Tuning.starSpread * stage.scale)
    return Stars.brightest.compactMap { star in
      let seen = Sky.altitudeAzimuth(
        rightAscension: star[0], declination: star[1], latitude: latitude, longitude: longitude,
        day: day)
      let turn = (seen.azimuth - facing + 180).wrapped(360) - 180
      let x = stage.width / 2 + turn * cos(Sky.radians(seen.altitude)) * perDegree
      let y = stage.horizon - seen.altitude * perDegree
      guard seen.altitude >= Tuning.lowestStar, x > 4, x < stage.width - 4, y >= 4, y >= clear + 3
      else { return nil }
      let bright = ((4.2 - star[2]) / 4.8).clamped()
      return Placed(x: x, y: y, radius: 0.55 + 1.05 * bright, opacity: 0.42 + 0.55 * bright)
    }
  }

  /// The faint ones behind them, not from any catalog.
  static func faintStars(
    stage: Stage, floor: Double, clear: Double, count: Int, seed: Int
  ) -> [Placed] {
    var dice = Dice(seed)
    var out: [Placed] = []
    for _ in 0..<max(0, count) {
      let x = dice.between(4, stage.width - 4)
      let y = floor * pow(dice.roll(), 1.15)
      let v = dice.roll()
      if y < clear, x < stage.width * 0.86 { continue }
      out.append(
        Placed(x: x, y: y, radius: 0.5 + 0.75 * v * v * v, opacity: 0.55 * (0.25 + 0.6 * v * v)))
    }
    return out
  }

  static func moonIsUp(span: Span?, now: Date, latitude: Double, longitude: Double) -> Bool {
    let from = span?.lock ?? now
    let length = span.map { $0.unlock.timeIntervalSince($0.lock) } ?? 0
    return (0...24).contains { i in
      Moon(
        at: from.addingTimeInterval(length * Double(i) / 24), latitude: latitude,
        longitude: longitude
      ).altitude > Tuning.moonSeenAbove
    }
  }

  /// A flat moon. When the lit part is thin its dark side glows a little.
  static func disc(x: Double, y: Double, radius r: Double, moon: Moon) -> [Element] {
    let dim = max(0, 0.2 * pow(1 - moon.lit, 3))
    var out = [
      Element(
        .moon, .ellipse(Box(x: x - r, y: y - r, width: r * 2, height: r * 2)),
        .solid(Tint("#9fb0dc")), opacity: dim + 0.03)
    ]
    guard moon.lit > 0.02 else { return out }
    // Drawn lit on the right, then turned to face the sun.
    let turn = Sky.radians(moon.tilt - 270)
    func at(_ dx: Double, _ dy: Double) -> Point {
      Point(x + dx * cos(turn) + dy * sin(turn), y - dx * sin(turn) + dy * cos(turn))
    }
    let round = 0.5522847498
    let edge = r * (1 - 2 * moon.lit)
    let steps: [Step] = [
      .move(at(0, -r)),
      .curve(at(r * round, -r), at(r, -r * round), at(r, 0)),
      .curve(at(r, r * round), at(r * round, r), at(0, r)),
      .curve(at(edge * round, r), at(edge, r * round), at(edge, 0)),
      .curve(at(edge, -r * round), at(edge * round, -r), at(0, -r)),
      .close,
    ]
    out.append(Element(.moon, .path(steps), .solid(Tint("#d5dcf2")), opacity: 0.82))
    return out
  }

  static func elements(
    stage: Stage, spec: WindowSpec, line: Double, now: Date,
    span: Span?, place: SkyPlace, words: [Box], clearOfWords: Bool
  ) -> [Element] {
    let moon = Moon(at: now, latitude: place.latitude, longitude: place.longitude)
    let radius = max(3.2, stage.width * Tuning.moonSize)
    let (x, h) = (stage.evening, stage.lightHeight)
    let top = max(stage.ceiling, min(stage.horizon - h * 3.1, line - h * 1.25))
    // Clear of the land even where the words leave it little sky.
    let moonY = max(
      top + radius + 2, min(top + max(stage.lightHeight * 0.55, radius + 2), line - radius - 16))
    let clear = stage.starsFrom
    let floor = stage.horizon - (stage.horizon - line) * 0.7
    let count = stage.width * stage.horizon / Tuning.faintStarsPer * (1 - 0.45 * moon.lit)
    var stars = faintStars(
      stage: stage, floor: floor, clear: clear, count: Int(count), seed: 14)
    if stage.tall || stage.isPage {
      stars += brightStars(
        stage: stage, clear: clear, latitude: place.latitude,
        longitude: place.longitude, date: now)
    }
    // In the small widget the moon keeps as far from the words as the light does, or isn't drawn.
    let face = Box(x: x - radius, y: moonY - radius, width: radius * 2, height: radius * 2)
    let inTheWay = clearOfWords && words.contains { $0.grown(Tuning.smallClear).meets(face) }
    let shown =
      moon.lit > 0.01 && !inTheWay
      && moonIsUp(span: span, now: now, latitude: place.latitude, longitude: place.longitude)

    var out = stars.filter { star in
      let nearMoon = hypot(star.x - x, star.y - moonY) < radius * 2.2
      let inWords = words.contains {
        star.x > $0.x - 14 && star.x < $0.maxX + 20 && star.y > $0.y - Tuning.quietAbove
          && star.y < $0.maxY + Tuning.quietBelow
      }
      return !nearMoon && !inWords
    }.map { star in
      Element(
        .star,
        .ellipse(
          Box(
            x: star.x - star.radius, y: star.y - star.radius, width: star.radius * 2,
            height: star.radius * 2)),
        .solid(.white), opacity: star.opacity)
    }
    guard shown else { return out }
    let halo = radius * 6
    let glow = Tint(Tuning.nightGlow)
    out.append(
      Element(
        .glow,
        .ellipse(
          Box(x: x - halo, y: moonY - halo, width: halo * 2, height: halo * 2)),
        .radial([
          Stop(0, glow, 0.16 * moon.lit), Stop(0.35, glow, 0.06 * moon.lit),
          Stop(1, glow, 0),
        ])))
    out += disc(x: x, y: moonY, radius: radius, moon: moon)
    return out
  }
}
