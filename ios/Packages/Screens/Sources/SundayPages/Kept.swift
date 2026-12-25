import Foundation
import Promises

/// What only these pages need to remember: whether "just the lock" has had its answer, and the
/// Sunday they kept the plan as it was. Which Sundays were looked through is the plan's to know.
public struct SundayKept: Codable, Sendable, Equatable {
  public var justTheLockAsked = false
  public var keptPlan: Night?

  public init(justTheLockAsked: Bool = false, keptPlan: Night? = nil) {
    self.justTheLockAsked = justTheLockAsked
    self.keptPlan = keptPlan
  }

  /// Whatever another version didn't write is as if it never happened.
  public init(from decoder: any Decoder) throws {
    let held = try decoder.container(keyedBy: CodingKeys.self)
    keptPlan = (try? held.decodeIfPresent(Night.self, forKey: .keptPlan)) ?? nil
    justTheLockAsked =
      (try? held.decodeIfPresent(Bool.self, forKey: .justTheLockAsked)) ?? false
  }
}

extension OwnKey where Value == SundayKept {
  static var sunday: Self { .init("sunday") }
}

extension OwnState {
  static let sundayPart = "sunday"

  /// Whoever carries out `AppCommand.own` calls this. False when the command is another part's.
  public mutating func keepSunday(_ command: OwnCommand) -> Bool {
    guard let kept = command.read(as: SundayKept.self, for: Self.sundayPart) else {
      return false
    }
    self[.sunday] = kept
    return true
  }
}

extension Snapshot {
  var sundayKept: SundayKept { own[.sunday] ?? SundayKept() }
}
