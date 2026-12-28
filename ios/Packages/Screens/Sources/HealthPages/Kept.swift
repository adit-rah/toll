import Promises

/// What the health pages keep: only that a question was asked, and never an answer. It stays out of
/// backups all the same.
public struct HealthKept: Codable, Sendable, Equatable {
  /// "Do any of these happen to you?" has been answered.
  var askedSigns = false

  public init() {}

  public var asked: Bool { askedSigns }

  /// Kept as asked from when the page is put up, answered or not.
  public mutating func askedWhatHappensAtNight() { askedSigns = true }

  /// For a file that's there and can't be read: nothing may treat the question as never asked.
  public static var unread: Self {
    var kept = Self()
    kept.askedSigns = true
    return kept
  }

  /// What another version didn't write was never asked, so the worst is that it's asked again.
  public init(from decoder: any Decoder) throws {
    let held = try decoder.container(keyedBy: CodingKeys.self)
    askedSigns = (try? held.decodeIfPresent(Bool.self, forKey: .askedSigns)) ?? false
  }
}

extension OwnKey where Value == HealthKept {
  public static var health: Self { .init("health") }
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
