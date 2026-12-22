import Foundation

/// The sky behind Tonight (D144): by evening, night and morning, Your sky's night with a
/// field of background stars; by day, a pale sky (Dark keeps a faint few). Light has none (D167). It isn't Your sky: no
/// constellations, no lines, no names. The stars grow with each night the lock ran (Your sky's
/// count) and level off, and like Your sky they only add (D79): a night lit never takes a star away
/// or dims one. They stay below Your sky's stars, drawn whole, and nothing here moves.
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
  /// points, its opacity, and whether it has a soft glow (a few of the larger ones).
  public struct Star: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var radius: Double
    public var brightness: Double
    public var glow = false

    public init(x: Double, y: Double, radius: Double, brightness: Double, glow: Bool = false) {
      self.x = x
      self.y = y
      self.radius = radius
      self.brightness = brightness
      self.glow = glow
    }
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
  /// By day, in Dark: the first few, faint (`sky.tonightDayStars`).
  public var dayField: [Star]
  /// Whether the nebula shows (D145): not while Dusk is off, which stays still and calm.
  public var nebula = true
  /// Whether a lock is on (D155): any block, from its start to its end, through a pause. The
  /// nebula holds still then, since Tonight is the screen glanced at in bed.
  public var locked = false
  /// Inside the night's hours with `sky.tonightBlackAtNight` on (D166): true black with the stars
  /// alone, no gradient, dust or nebula.
  public var black = false

  public init(nights: Int = 0, light: Light = .night, config: TollConfig = .defaults) {
    let nights = max(0, nights)
    self.nights = nights
    self.light = light
    let level = Self.brightness(nights: nights, config: config)
    let places = Self.places(Self.count(nights: nights, config: config), config: config)
    field = places.map { place in
      var star = place
      star.brightness *= level
      return star
    }
    let sky = config.sky
    dayField = places.prefix(max(0, sky.tonightDayStars)).map { place in
      var star = place
      star.brightness *= sky.tonightDayBrightness
      star.glow = false
      return star
    }
  }

  /// Tonight's sky as of `now`, from every night that ran (`NightsRan`).
  init(
    state: DuskState, log: [Transition], history: [PastNight], now: Date, calendar: Calendar,
    off: Bool, config: TollConfig
  ) {
    let ran = NightsRan.keys(state: state, log: log, history: history, now: now, calendar: calendar)
    self.init(
      nights: ran.count, light: Light(at: now, calendar: calendar, config: config), config: config)
    nebula = !off
    locked = Self.locked(state)
    black =
      config.sky.tonightBlackAtNight && Palette.at(state, now: now, calendar: calendar) == .night
  }

  /// A lock is on while any block is on (D155). A pause keeps its block on until the block ends,
  /// so the night stays still from the lock's start to its end; a time away locks nothing.
  static func locked(_ state: DuskState) -> Bool { state.isBlocking }

  /// The stars a sky in this light and appearance shows: none in Light, which has no sky; by day
  /// in Dark, the faint few.
  public func stars(in light: Light, dark: Bool) -> [Star] {
    guard dark else { return [] }
    return light == .day ? dayField : field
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
  /// seeded jitter takes away its grid. `brightness` is the star's share of the sky's, 0.45 to 1;
  /// a glowing star is a quarter larger.
  static func places(_ count: Int, config: TollConfig) -> [Star] {
    guard count > 0 else { return [] }
    let sky = config.sky
    var random = SplitMix(seed: 0x7019_5C1E)
    return (1...count).map { index in
      let x = halton(index, base: 2) + (random.unit() - 0.5) * 0.04
      let y = halton(index, base: 3) + (random.unit() - 0.5) * 0.04
      let faint = random.unit()
      let size = random.unit()
      let glow = random.unit() < sky.tonightGlowShare
      let radius = sky.tonightRadiusFrom + (sky.tonightRadiusUpTo - sky.tonightRadiusFrom) * size
      return Star(
        x: min(1, max(0, x)), y: min(1, max(0, y)), radius: glow ? radius * 1.25 : radius,
        brightness: 0.45 + 0.55 * faint * faint, glow: glow)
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

  /// Points kept clear between a star's disc and a word, and how many of its radii a glowing star's
  /// light reaches.
  public static let clearMargin = 10.0
  public static let haloReach = 4.4

  /// The stars left once those behind text are taken out: a star whose disc comes within `margin`
  /// points of a box isn't drawn, so every word keeps the contrast it has on the plain sky.
  /// `width` and `height` are the star field's, in the boxes' points.
  public static func clear(
    _ stars: [Star], width: Double, height: Double, of boxes: [Box], margin: Double = clearMargin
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
