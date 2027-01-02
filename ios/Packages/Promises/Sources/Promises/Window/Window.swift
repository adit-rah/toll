import Foundation

public struct WindowID: RawRepresentable, Hashable, Codable, Sendable {
  public let rawValue: String
  public init(rawValue: String) { self.rawValue = rawValue }

  /// Always inside the app. Anything that can't be drawn becomes this.
  public static let rooftops = WindowID(rawValue: "roofs")
  public static let openSea = WindowID(rawValue: "sea")
  public static let plainSky = WindowID(rawValue: "plain")
  /// The windows that are free on every phone, in the order they're shown.
  public static let free: [WindowID] = [.rooftops, .openSea, .plainSky]
}

/// Everything the engine is given. The same facts always draw the same picture, so the app and the
/// widget agree, and a test can ask for any second of any night. It isn't told who paid, or for what.
public struct WindowFacts: Codable, Sendable, Equatable {
  public var window: WindowID
  public var now: Date
  /// The lock this evening leads to, or the one that's on. Nil when nothing will lock: no light.
  public var span: Span?
  public var sky: SkyPlace
  /// False with Reduce Motion, in Low Power Mode, or with "Moving details" off. It stands still; it
  /// isn't gone.
  public var moves: Bool
  /// Another number for each time the app starts, so clouds and birds don't pass for everyone at the same
  /// second.
  public var seed: Int

  public init(
    window: WindowID, now: Date, span: Span?, sky: SkyPlace, moves: Bool, seed: Int = 0
  ) {
    self.seed = seed
    self.window = window
    self.now = now
    self.span = span
    self.sky = sky
    self.moves = moves
  }
}

/// Roughly where someone's sky is: the main city of their time zone until they correct it. It moves
/// the picture and never the lock.
public struct SkyPlace: Codable, Sendable, Equatable {
  public let city: String
  public let latitude: Double
  public let longitude: Double
  public let timeZone: String
  public let snowyWinters: Bool
  public let corrected: Bool

  public init(
    city: String, latitude: Double, longitude: Double, timeZone: String, snowyWinters: Bool,
    corrected: Bool = false
  ) {
    self.city = city
    self.latitude = latitude
    self.longitude = longitude
    self.timeZone = timeZone
    self.snowyWinters = snowyWinters
    self.corrected = corrected
  }
}

public enum Ownership: Codable, Sendable, Equatable {
  case free, notOwned
  case trying(until: Date)
  case waitingForApproval, owned, refunded
}

public enum OnPhone: Codable, Sendable, Equatable {
  case builtIn, notHere
  case downloading(Double)
  case ready(version: Int)
  case damaged
}

/// Which windows are on this phone and which is in use. It knows no prices.
public protocol WindowLibrary: Sendable {
  /// Always something that can be drawn now.
  var inUse: WindowID { get }
  func state(_ id: WindowID) -> (Ownership, OnPhone)
}

/// The shop is told when it closes and when it opens, and nothing else about anyone's night.
public enum ShopHours: Codable, Sendable, Equatable {
  case open(until: Date?)
  case closed(until: Date)
}

public enum WindowCommand: Codable, Sendable, Equatable {
  /// Refused while apps are locked: a picture never changes in the night.
  case use(WindowID)
  case tryTonight(WindowID)
  case buy(ShopItem)
  case choseFree(WindowID)
  case restore
  case movingDetails(Bool)
  /// Their city, when the time zone's guess is wrong.
  case setSky(SkyPlace)
}

public enum ShopItem: Codable, Sendable, Equatable {
  case window(WindowID)
  case every
  case giftWindow(WindowID, to: UUID)
  case giftEvery(to: UUID)
}
