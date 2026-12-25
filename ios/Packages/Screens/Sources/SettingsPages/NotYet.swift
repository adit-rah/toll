import Promises

/// What this build doesn't do yet. Its switch isn't shown and nothing here promises it. The app's start
/// says which, and takes each one away once something does it.
public enum NotYet: Hashable, Sendable {
  case message(MessageSwitch)
  /// The home screen's order, and what's hidden on it.
  case homeScreen
  case alarms

  var id: String {
    switch self {
    case .message(let which): "message." + which.rawValue
    case .homeScreen: "home"
    case .alarms: "alarms"
    }
  }
}

/// A row a build adds under all the others. What it's for stays with whoever adds it.
public struct AddedRow: Codable, Sendable, Equatable {
  /// The part that a tap sends `true` to.
  public var part: String
  public var name: String

  public init(part: String, name: String) {
    self.part = part
    self.name = name
  }
}

extension OwnKey where Value == [AddedRow] {
  public static var addedRows: Self { .init("settings.added") }
}
extension OwnKey where Value == Set<String> {
  /// The pages about how sleep works read the same name.
  static var notYet: Self { .init("settings.not-yet") }
}

extension OwnState {
  public mutating func hideInSettings(_ missing: Set<NotYet>) {
    self[.notYet] = Set(missing.map(\.id))
  }

  func does(_ what: NotYet) -> Bool { self[.notYet]?.contains(what.id) != true }

  var switches: [MessageSwitch] { MessageSwitch.allCases.filter { does(.message($0)) } }
}
