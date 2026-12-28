/// What iPhone lets the app know of where they are.
public enum PlaceAccess: String, Codable, Sendable, Equatable {
  case notAsked, refused
  /// Only while the app is open, or only roughly. iPhone can't say when they come home.
  case whileOpen
  case always
}

/// What a page sends about places. It never holds where anything is.
public enum PlaceOrder: Codable, Sendable, Equatable {
  public static let part = "places"
  /// Home is where they are now, and apps lock only there.
  case setHome(name: String)
  case onlyAtHomeOff
  /// The sky of the big city nearest to them.
  case skyHere
}

extension OwnKey where Value == PlaceAccess {
  public static var placeAccess: Self { .init("places.access") }
}
