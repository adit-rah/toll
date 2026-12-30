/// A page's name. Each part of the app declares its own, in an extension beside the page.
public struct PageID: RawRepresentable, Hashable, Codable, Sendable {
  public let rawValue: String
  public init(rawValue: String) { self.rawValue = rawValue }
  public init(_ name: String) { rawValue = name }

  // The four tabs.
  public static let tonight = PageID("tonight")
  public static let sleep = PageID("sleep")
  public static let friends = PageID("friends")
  public static let settings = PageID("settings")
}
