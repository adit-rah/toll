import Foundation

/// The quiet sky behind Tonight (D144, a trial): by evening, night and morning, Your sky's night
/// with a field of small background stars; by day, a pale sky with none. It isn't Your sky: no
/// constellations, no lines, no names. The stars grow a little with each night the lock ran (Your
/// sky's count) and level off, and like Your sky they only add (D79): a night lit never takes a
/// star away or dims one. They stay far fainter than Your sky's stars, and nothing here moves.
public struct TonightSky: Equatable, Sendable {
  /// The hour's light: Your sky's three (`SkyLight`), with the day apart.
  public enum Light: String, CaseIterable, Sendable {
    case day, evening, night, morning

    public init(at date: Date, calendar: Calendar, config: TollConfig = .defaults) {
      let hour = calendar.component(.hour, from: date)
      if (config.sky.tonightDayFromHour..<config.sky.eveningFromHour).contains(hour) {
        self = .day
        return
      }
      switch SkyLight(at: date, calendar: calendar, config: config) {
      case .evening: self = .evening
      case .night: self = .night
      case .morning: self = .morning
      }
    }
  }

  /// A background star: where it sits in the star field (0 to 1 across and down), its radius in
  /// points and its opacity.
  public struct Star: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var radius: Double
    public var brightness: Double
  }

  /// A rectangle in points that stars keep out of: a line of text or a control.
  public struct Box: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
      self.x = x
      self.y = y
      self.width = width
      self.height = height
    }
  }

  /// Nights the lock ran, Your sky's count.
  public var nights: Int
  /// The light at the snapshot's hour. The view keeps the one it opened with, as Your sky does.
  public var light: Light
  /// The stars the nights have lit, for an evening, night or morning sky.
  public var field: [Star]

  public init(nights: Int = 0, light: Light = .night, config: TollConfig = .defaults) {
    let nights = max(0, nights)
    self.nights = nights
    self.light = light
    let level = Self.brightness(nights: nights, config: config)
    field = Self.places(Self.count(nights: nights, config: config)).map { place in
      Star(x: place.x, y: place.y, radius: place.radius, brightness: level * place.weight)
    }
  }

  /// Tonight's sky as of `now`, from every night that ran (`NightsRan`).
  init(
    state: DuskState, log: [Transition], history: [PastNight], now: Date, calendar: Calendar,
    config: TollConfig
  ) {
    let ran = NightsRan.keys(state: state, log: log, history: history, now: now, calendar: calendar)
    self.init(
      nights: ran.count, light: Light(at: now, calendar: calendar, config: config), config: config)
  }

  /// The stars a sky in this light shows: none by day.
  public func stars(in light: Light) -> [Star] {
    light == .day ? [] : field
  }

  /// How far the nights have taken the sky, 0 to 1: quick at first, slower and slower, never back.
  static func growth(nights: Int, config: TollConfig) -> Double {
    1 - exp(-Double(max(0, nights)) / max(1, config.sky.tonightGrowthNights))
  }

  static func count(nights: Int, config: TollConfig) -> Int {
    let sky = config.sky
    let more = Double(max(0, sky.tonightStarsUpTo - sky.tonightStarsFrom))
    return sky.tonightStarsFrom + Int((more * growth(nights: nights, config: config)).rounded())
  }

  static func brightness(nights: Int, config: TollConfig) -> Double {
    let sky = config.sky
    return sky.tonightBrightnessFrom
      + (sky.tonightBrightnessUpTo - sky.tonightBrightnessFrom)
      * growth(nights: nights, config: config)
  }

  /// The first `count` places a star can take, always in the same order, so a sky with more stars
  /// keeps every star of a sky with fewer. A Halton sequence spreads any first few evenly; a small
  /// seeded jitter takes away its grid. `weight` is the star's share of the sky's brightness.
  static func places(_ count: Int) -> [(x: Double, y: Double, radius: Double, weight: Double)] {
    guard count > 0 else { return [] }
    var random = SplitMix(seed: 0x7019_5C1E)
    return (1...count).map { index in
      let x = halton(index, base: 2) + (random.unit() - 0.5) * 0.04
      let y = halton(index, base: 3) + (random.unit() - 0.5) * 0.04
      let faint = random.unit()
      return (
        min(1, max(0, x)), min(1, max(0, y)), 0.45 + 0.5 * random.unit(),
        0.45 + 0.55 * faint * faint
      )
    }
  }

  static func halton(_ index: Int, base: Int) -> Double {
    var fraction = 1.0
    var result = 0.0
    var rest = index
    while rest > 0 {
      fraction /= Double(base)
      result += fraction * Double(rest % base)
      rest /= base
    }
    return result
  }

  /// The stars left once those behind text are taken out: a star whose disc comes within `margin`
  /// points of a box isn't drawn, so every word keeps the contrast it has on the plain sky.
  /// `width` and `height` are the star field's, in the boxes' points.
  public static func clear(
    _ stars: [Star], width: Double, height: Double, of boxes: [Box], margin: Double = 10
  ) -> [Star] {
    stars.filter { star in
      let x = star.x * width
      let y = star.y * height
      let reach = margin + star.radius
      return !boxes.contains { box in
        x > box.x - reach && x < box.x + box.width + reach && y > box.y - reach
          && y < box.y + box.height + reach
      }
    }
  }
}
