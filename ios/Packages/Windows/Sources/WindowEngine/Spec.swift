import Foundation
import Promises
import Synchronization

/// A window, as its file describes it. Colors are "#rrggbb" or a name the engine knows; points are
/// three words, see `PathText`.
public struct WindowSpec: Decodable, Sendable {
  public var id: String
  public var version: Int
  /// The oldest engine that can draw it.
  public var engine: Int
  /// Where the light sets and where it rises: a share of the width, and how high above the horizon
  /// the land stands there. The light goes down behind that line at every hour.
  var evening: [Double]
  var morning: [Double]
  /// How far that line is above the page's first word on the home screen.
  var line: Double
  /// How high above the line the land may reach there, if not as high as usual.
  var reach: Double?
  /// How many points more the land takes to turn into the page's ground, by night and by day.
  var soft: [Double]?
  /// How well words read on its sky, if a pale one needs more than usual.
  var contrast: Double?
  /// Its near land is a page's ground just as it is: the words that stand there read on it.
  var landIsGround: Bool?
  /// Clouds after the lock: no stars and no moon.
  var cloudy: Bool?
  /// The edge of a world seen from high up, for each time.
  var rim: [String: String]?
  /// Four colors, top to horizon, for each time.
  var sky: [String: [String]]
  /// Far, middle and near land for each time.
  var land: [String: [String]]
  var layers: [Layer]
  var clouds: Clouds?
  var passing: [Passes]?

  public struct Layer: Decodable, Sendable {
    var kind: Kind
    var name: String?
    /// Path text, for a shape.
    var d: String?
    /// One color, or "offset color" pairs for a gradient from top to bottom.
    var paint: [String]?
    /// Used instead by daylight.
    var day: [String]?
    var opacity: Double?
    var lockedOpacity: Double?
    var stroke: Double?
    /// All of these must hold: "tall", "big", "page", "small", "snow", "unlocked", "lit", "night".
    var when: [String]?
    /// Land the light can go behind.
    var hides: Bool?
    /// How strong it is in a one-color picture. Without it, it isn't in one.
    var mono: Double?
    /// How strong it is at each time, as a share of `opacity`: eve, late, lock, day, dawn.
    var by: [Double]?
    /// Also drawn upside down below the horizon, this strong.
    var mirror: Double?
    /// How many points it stands above the horizon. Where a view may not reach that high, it's
    /// drawn that much lower.
    var fits: Double?
    /// A light that's on while more than this share of the lights are.
    var goesOut: Double?
    /// Fades away with the daylight.
    var afterDark: Bool?
    /// Farther off than the light, which hangs in front of it.
    var beyond: Bool?
    /// Narrow gaps here are meant, so they aren't filled in.
    var open: Bool?

    var seed: Int?
    /// Above (negative) or below the horizon.
    var base: Double?
    // A roofline
    var low: Double?
    var high: Double?
    var widths: [Double]?
    var scale: Double?
    var pitched: Double?
    /// The roofline the light goes down behind.
    var behindLight: Bool?
    // A ridge
    var amplitude: Double?
    var roughness: Double?
    /// The points a ridge goes through, for a mountain someone drew.
    var through: String?
    /// The ridge's base as a share of the way from the horizon to the bottom edge.
    var deep: Double?
    /// How thick a band it is. Without it, it goes to the bottom.
    var depth: Double?
    /// It joins itself, so it can go by without end.
    var loops: Bool?
    // Lit windows on a roofline
    var on: String?
    var size: Double?
    var gaps: [Double]?
    var below: Double?
    // Ripples and falling things
    var count: Int?
    // A glow under the light
    var radius: [Double]?
    /// How much wider light on water gets as it comes nearer.
    var spread: Double?
    // A street: for each side the houses, nearest first, from and to how many meters off, how high,
    // and 1 for a gable
    var left: [[Double]]?
    var right: [[Double]]?
    // What moves
    var at: String?
    var layers: [Layer]?
    var speed: Double?
    var rest: Double?
    var margin: Double?
    var slant: Double?
    var sway: Double?
    /// How tall each dot is for its width.
    var squash: Double?
    // What a moving thing does besides
    /// It repeats this share of the width apart, and goes by without end.
    var every: Double?
    /// Where it rests, if not where it travels: points lower, and how large.
    var arrive: [Double]?
    /// The point it grows and shrinks about.
    var about: String?
    var swing: Swing?
    /// Light on water that shimmers.
    var glint: Bool?

    public enum Kind: String, Decodable, Sendable {
      case shape, roofline, ridge, windows, ripples, shimmer, glow, dots, stars, globe
      case street
      case smoke, drift, fall
    }

    var isAlive: Bool { [.smoke, .drift, .fall].contains(kind) || glint == true }
  }

  /// The newest kind of window this engine draws.
  public static let engineVersion = 4

  /// Nil for a file with anything wrong in it; `faults` says what.
  public static func read(_ data: Data) -> WindowSpec? {
    guard faults(in: data).isEmpty else { return nil }
    return try? JSONDecoder().decode(WindowSpec.self, from: data)
  }

  /// The window with this id from inside the package. A missing or damaged one is Plain sky.
  public static func named(_ id: WindowID) -> WindowSpec {
    load(id.rawValue) ?? load(WindowID.plainSky.rawValue) ?? .bare
  }

  static func file(_ name: String) -> Data? {
    Bundle.module.url(forResource: name, withExtension: "json").flatMap {
      try? Data(contentsOf: $0)
    }
  }

  /// Each of the package's windows is read and checked once. Nil is remembered too.
  private static let kept = Mutex<[String: WindowSpec?]>([:])

  private static func load(_ name: String) -> WindowSpec? {
    kept.withLock { kept in
      if let known = kept[name] { return known }
      let spec = file(name).flatMap(read)
      kept[name] = .some(spec)
      return spec
    }
  }

  /// Only if the package itself were broken: a sky and nothing else.
  private static var bare: WindowSpec {
    let times = ["eve", "late", "lock", "day", "dawn"]
    return WindowSpec(
      id: "bare", version: 1, engine: 1, evening: [0.8, 0], morning: [0.3, 0], line: 200,
      sky: Dictionary(
        uniqueKeysWithValues: times.map { ($0, Array(repeating: "#0b1029", count: 4)) }),
      land: Dictionary(
        uniqueKeysWithValues: times.map { ($0, Array(repeating: "#060714", count: 3)) }),
      layers: [])
  }
}
