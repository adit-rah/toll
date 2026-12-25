import Promises

/// The day after a night someone called bad.
public struct RoughDay: Codable, Sendable, Equatable {
  /// The night it was.
  public let night: Night
  /// They asked for the plan for today on their Home Screen.
  public let onHomeScreen: Bool

  static let part = "bad-night"

  func sent() -> [PageStep] {
    (try? OwnCommand(Self.part, self)).map { [.send(.own($0))] } ?? []
  }
}

extension OwnKey where Value == RoughDay {
  public static var roughDay: Self { .init("bad-night") }
}

extension OwnState {
  /// Whoever carries out `AppCommand.own` calls this. False when the command is another part's.
  public mutating func keepRoughDay(_ command: OwnCommand) -> Bool {
    guard let day = command.read(as: RoughDay.self, for: RoughDay.part) else { return false }
    self[.roughDay] = day
    return true
  }
}
