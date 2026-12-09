import Foundation
import Testing

@testable import TollCore

/// Tonight's quiet sky (D144): a day sky by day, Your sky's night otherwise, and background stars
/// that grow with the nights lit, level off, never dim, stay far fainter than Your sky's, and keep
/// out from behind text.
struct TonightSkyTests {
  let config = TollConfig.defaults

  /// By day from 8 am to the evening's 4 pm; Your sky's evening, night and morning otherwise.
  @Test(arguments: [
    (5, TonightSky.Light.morning), (7, .morning), (8, .day), (13, .day), (15, .day),
    (16, .evening), (20, .evening), (21, .night), (23, .night), (0, .night), (4, .night),
  ])
  func lightByTheHour(_ hour: Int, _ light: TonightSky.Light) {
    #expect(TonightSky.Light(at: date(2026, 12, 9, hour), calendar: london) == light)
  }

  /// Variant B (the defaults): Dark shows the nights' field, and by day its first few, faint;
  /// Light is a wash with no stars.
  @Test func whichStarsShow() {
    let sky = TonightSky(nights: 30)
    for light in [TonightSky.Light.evening, .night, .morning] {
      #expect(sky.stars(in: light, dark: true) == sky.field)
    }
    let day = sky.stars(in: .day, dark: true)
    #expect(day.count == config.sky.tonightDayStars)
    #expect(zip(day, sky.field).allSatisfy { $0.x == $1.x && $0.brightness < $1.brightness })
    #expect(day.allSatisfy { !$0.glow && $0.brightness <= config.sky.tonightDayBrightness })
    for light in TonightSky.Light.allCases {
      #expect(sky.stars(in: light, dark: false).isEmpty)
    }
    #expect(!sky.field.isEmpty)
  }

  /// Variant A (`Sky.tonightQuiet`): none by day in either appearance, ink stars in Light.
  @Test func quietVariant() {
    var quiet = config
    quiet.sky = .tonightQuiet
    let sky = TonightSky(nights: 30, config: quiet)
    #expect(sky.stars(in: .day, dark: true).isEmpty && sky.stars(in: .day, dark: false).isEmpty)
    #expect(sky.stars(in: .night, dark: false) == sky.field)
    #expect(sky.field.allSatisfy { !$0.glow && $0.radius <= 0.95 && $0.brightness <= 0.55 })
    #expect(sky.field.count < TonightSky(nights: 30).field.count)
  }

  /// More stars and brighter ones as nights are lit, slowly, then level: none past the caps.
  @Test func growsThenLevels() {
    let sky = config.sky
    #expect(TonightSky(nights: 0).field.count == sky.tonightStarsFrom)
    let counts = [1, 7, 30, 100].map { TonightSky(nights: $0).field.count }
    #expect(counts == counts.sorted() && Set(counts).count == counts.count)
    #expect(TonightSky(nights: 1000).field.count == sky.tonightStarsUpTo)
    let levels = [1, 7, 30, 100, 1000].map { TonightSky.brightness(nights: $0, config: config) }
    #expect(levels == levels.sorted())
    #expect(abs(levels[4] - sky.tonightBrightnessUpTo) < 0.001)
    // Level: the second year adds next to nothing.
    #expect(TonightSky(nights: 730).field.count - TonightSky(nights: 365).field.count <= 1)
  }

  /// It only adds (D79): each night keeps every star of the night before, where it was, at least
  /// as bright.
  @Test func neverDims() {
    var before = TonightSky(nights: 0).field
    for nights in 1...400 {
      let after = TonightSky(nights: nights).field
      #expect(after.count >= before.count)
      for (old, new) in zip(before, after) {
        #expect(old.x == new.x && old.y == new.y && old.radius == new.radius)
        #expect(new.brightness >= old.brightness)
      }
      before = after
    }
  }

  /// Your sky's stars are drawn whole with a halo, the brightest 2.6 pt: Tonight's are never
  /// whole and stay smaller, so the constellations in Your sleep stay the brightest. About one
  /// in ten glows, a quarter larger.
  @Test func belowYourSky() {
    let field = TonightSky(nights: 10_000).field
    for star in field {
      #expect(star.brightness <= config.sky.tonightBrightnessUpTo && star.brightness < 1)
      #expect(star.radius <= config.sky.tonightRadiusUpTo * 1.25 && star.radius < 2.6)
    }
    let glowing = field.filter(\.glow).count
    #expect(glowing >= 2 && glowing <= 12)
  }

  /// From the first night, the field is visible: B starts at its own count and opacity.
  @Test func visibleFromTheFirstNight() {
    let first = TonightSky(nights: 1).field
    #expect(first.count >= config.sky.tonightStarsFrom)
    let level = TonightSky.brightness(nights: 1, config: config)
    #expect(level >= config.sky.tonightBrightnessFrom)
    // About 95% of the way by 100 nights.
    let share =
      (TonightSky.brightness(nights: 100, config: config) - config.sky.tonightBrightnessFrom)
      / (config.sky.tonightBrightnessUpTo - config.sky.tonightBrightnessFrom)
    #expect(share > 0.93)
  }

  /// The places spread over the whole field, not clumped: every quarter of it gets some.
  @Test func spreadOut() {
    let field = TonightSky(nights: 30).field
    for (right, low) in [(false, false), (true, false), (false, true), (true, true)] {
      #expect(field.contains { ($0.x >= 0.5) == right && ($0.y >= 0.5) == low })
    }
    #expect(field.allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) })
  }

  /// A star within the margin of a box (a line of text) isn't drawn; one clear of it is.
  @Test func keepsOutFromBehindText() {
    let near = TonightSky.Star(x: 0.5, y: 0.5, radius: 1, brightness: 0.5)
    let far = TonightSky.Star(x: 0.1, y: 0.1, radius: 1, brightness: 0.5)
    // The field is 400 × 400: `near` is at (200, 200), 8 pt from the box's left edge.
    let box = TonightSky.Box(x: 208, y: 150, width: 100, height: 100)
    let left = TonightSky.clear([near, far], width: 400, height: 400, of: [box])
    #expect(left == [far])
    #expect(
      TonightSky.clear([near, far], width: 400, height: 400, of: [box], margin: 5) == [near, far])
    #expect(TonightSky.clear([near, far], width: 400, height: 400, of: []) == [near, far])
  }

  /// Tonight's snapshot counts the nights as Your sky does, night log included.
  @Test func countsYourSkysNights() {
    let history = (1...12).map { PastNight(night: date(2026, 11, $0, 0), ran: $0 != 5) }
    let home = HomeSnapshot(
      state: DuskState(), log: [], now: date(2026, 12, 9, 22), calendar: london, history: history)
    #expect(home.sky.nights == 11)
    #expect(home.sky.light == .night)
    #expect(home.sky.field == TonightSky(nights: 11).field)
  }
}
