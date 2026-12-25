import Foundation

/// A place someone set, without where it is: only what a page may say about it.
public struct PlaceNow: Sendable, Equatable, Identifiable {
  public let id: UUID
  public var name: String
  /// Whether the phone is there now. Nil when that isn't known.
  public var isThere: Bool?
  /// Whether iPhone lets the app tell when the phone is there.
  public var allowed: Bool

  public init(id: UUID, name: String, isThere: Bool? = nil, allowed: Bool = true) {
    self.id = id
    self.name = name
    self.isThere = isThere
    self.allowed = allowed
  }
}
