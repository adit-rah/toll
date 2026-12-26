import Promises

/// The windows that are free on every phone, and the ones that are sold, in the order they're shown.
public enum Catalog {
  public static let free: [WindowID] = [.rooftops, .openSea, .plainSky]
  public static let forSale: [WindowID] = ["lake", "rain", "train", "snow", "wing", "orbit"].map {
    WindowID(rawValue: $0)
  }
}

/// One thing Apple sells for the app. A gift is a product of its own, because it's bought for someone
/// else and can be bought again.
public enum Product: Hashable, Sendable {
  case window(WindowID)
  case every
  case gift(WindowID)

  public static let all: [Product] =
    Catalog.forSale.map { .window($0) } + [.every]
    + Catalog.forSale.map { .gift($0) }

  /// The end of its id in the store. The app's own id goes before it.
  public var key: String {
    switch self {
    case .window(let id): "window.\(id.rawValue)"
    case .every: "window.every"
    case .gift(let id): "gift.\(id.rawValue)"
    }
  }

  public init?(key: String) {
    guard let found = Self.all.first(where: { $0.key == key }) else { return nil }
    self = found
  }

  /// Nil for every window as a gift, which nothing can carry to a friend.
  public init?(_ item: ShopItem) {
    switch item {
    case .window(let id): self = .window(id)
    case .every: self = .every
    case .giftWindow(let id, _): self = .gift(id)
    case .giftEvery: return nil
    }
  }

  public var isGift: Bool {
    switch self {
    case .gift: true
    case .window, .every: false
    }
  }
}
