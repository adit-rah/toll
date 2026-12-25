import Foundation
import Promises

/// What Sunday remembers: the last week looked through, and whether "just the lock" has had its
/// answer.
public struct SundayKept: Codable, Sendable, Equatable {
  public var done: Night?
  public var justTheLockAsked = false

  public init(done: Night? = nil, justTheLockAsked: Bool = false) {
    self.done = done
    self.justTheLockAsked = justTheLockAsked
  }

  /// Whatever another version didn't write is as if it never happened.
  public init(from decoder: any Decoder) throws {
    let held = try decoder.container(keyedBy: CodingKeys.self)
    done = (try? held.decodeIfPresent(Night.self, forKey: .done)) ?? nil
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
