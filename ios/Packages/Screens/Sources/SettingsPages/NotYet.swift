import Promises

/// What this build doesn't do yet. Its switch isn't shown and nothing here promises it. The app's start
/// says which, and takes each one away once something does it.
public enum NotYet: Hashable, Sendable {
  case message(MessageSwitch)
  /// The home screen's order, and what's hidden on it.
  case homeScreen
  /// One of the home screen's parts, while nothing on it is hidden by its switch.
  case homePart(HomeOrder.Part)
  /// Nothing puts this to iPhone yet, so "What it can use" doesn't offer it.
  case asking(SystemQuestion)
  /// Nothing sends a notification when a lock fails, so nobody is told that they'd hear.
  case faultNotes
  /// Nothing offers anything for an early start yet, so that's not what the calendar is for.
  case earlyStarts

  var id: String {
    switch self {
    case .message(let which): "message." + which.rawValue
    case .homeScreen: "home"
    case .homePart(let part): "home." + part.rawValue
    case .faultNotes: "faults"
    case .earlyStarts: "early-starts"
    case .asking(let question): "asking." + question.rawValue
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
extension OwnKey where Value == [String] {
  static var notYet: Self { .init("settings.not-yet") }
}

extension OwnState {
  public mutating func hideInSettings(_ missing: Set<NotYet>) {
    // In order: a set is written in any, and then the same page would look like a new one.
    self[.notYet] = missing.map(\.id).sorted()
  }

  func does(_ what: NotYet) -> Bool { self[.notYet]?.contains(what.id) != true }

  var switches: [MessageSwitch] { MessageSwitch.allCases.filter { does(.message($0)) } }
}
