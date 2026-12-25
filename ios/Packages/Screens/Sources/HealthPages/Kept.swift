import Promises

/// What the health pages keep: which question the plan's caution came from, and never what was ticked.
/// It still says something about someone's health, so it stays out of backups.
public struct HealthKept: Codable, Sendable, Equatable {
  /// "Do any of these happen to you?" has been answered.
  var askedSigns = false
  /// The caution came from the health check alone, so the check may take it back. When this isn't
  /// known it stays.
  var fromCheck = false

  public init() {}
}

extension OwnKey where Value == HealthKept {
  static var health: Self { .init("health") }
}

extension OwnState {
  static let healthPart = "health"

  /// Whoever carries out `AppCommand.own` calls this. False when the command is another part's.
  public mutating func keepHealth(_ command: OwnCommand) -> Bool {
    guard let kept = command.read(as: HealthKept.self, for: Self.healthPart) else { return false }
    self[.health] = kept
    return true
  }
}

extension HealthKept {
  var saving: [PageStep] {
    (try? OwnCommand(OwnState.healthPart, self)).map { [.send(.own($0))] } ?? []
  }
}
