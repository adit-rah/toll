import Promises

/// The person someone chose to be first on "Call or text for help". It stays on this iPhone.
public struct SomeoneToCall: Codable, Sendable, Equatable {
  public var name: String
  public var number: String

  public init(name: String, number: String) {
    self.name = name
    self.number = number
  }
}

public enum HelpCommand: Codable, Sendable, Equatable {
  /// Nil forgets them.
  case callFirst(SomeoneToCall?)

  public static let part = "help"
}

extension OwnKey where Value == SomeoneToCall {
  static var callFirst: Self { .init("help.callFirst") }
  /// Who was just picked from iPhone's contacts. It's put in the snapshot that comes with the answer
  /// to `chooseContact`, and never saved: calling someone once at night leaves nothing behind.
  static var justPicked: Self { .init("help.justPicked") }
}

extension OwnState {
  public var callFirst: SomeoneToCall? {
    get { self[.callFirst].flatMap { $0.number.isEmpty ? nil : $0 } }
    set { self[.callFirst] = newValue }
  }
  public var justPicked: SomeoneToCall? {
    get { self[.justPicked].flatMap { $0.number.isEmpty ? nil : $0 } }
    set { self[.justPicked] = newValue }
  }
}
