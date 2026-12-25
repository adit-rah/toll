import Foundation

/// One thing the app knows about someone. The only thing models, cards and pages share: a reader never
/// learns how the number was made. "Not known" is a normal value, and every reader handles it.
public struct Fact<Value: Codable & Sendable & Equatable>: Codable, Sendable, Equatable {
  /// Nil is "not known".
  public let value: Value?
  /// Holds about 8 in 10 of the days it came from. Nil when there's no spread to speak of.
  public let within: Int?
  public let source: Source
  public let asOf: Date
  /// After this, nobody can use it. Nil for something that stays true until it's changed.
  public let ends: Date?

  public init(_ value: Value?, within: Int? = nil, source: Source, asOf: Date, ends: Date? = nil) {
    self.value = value
    self.within = within
    self.source = source
    self.asOf = asOf
    self.ends = ends
  }

  /// The value, unless it has ended.
  public func value(at now: Date) -> Value? {
    if let ends, now >= ends { return nil }
    return value
  }
}

/// There are three ways to know something. What someone said beats what was measured.
public enum Source: Codable, Sendable, Equatable {
  case told
  case measured(nights: Int)
  /// The guess that ships inside the app, before this person has any nights.
  case startingGuess
}
