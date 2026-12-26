import Foundation
import Promises

/// When one of iPhone's alarms rings.
public enum Rings: Hashable, Sendable {
  /// By the clock of wherever the phone is, so it follows them to another time zone. 1 is Sunday, as in
  /// `Calendar`.
  case weekly(Int, TimeOfDay)
  /// Once, the next time it's this late, by the clock of wherever the phone is.
  case next(TimeOfDay)
  case once(Date)
}

/// One alarm to hand to iPhone. Its id says when it rings, so a moved alarm is a new one and can be set
/// before the old one goes.
public struct SetAlarm: Hashable, Sendable, Identifiable {
  public let id: UUID
  public let rings: Rings
  /// The day of the week it stands for. Nil for a nap.
  let weekday: Int?
  /// For a later week, in case nobody opens the app before then.
  let spare: Bool

  init(_ kind: Kind, _ rings: Rings, weekday: Int?, spare: Bool = false) {
    self.rings = rings
    self.weekday = weekday
    self.spare = spare
    let (day, minute): (UInt8, UInt32) =
      switch rings {
      case .weekly(let day, let time): (UInt8(truncatingIfNeeded: day), UInt32(time.minutes))
      case .next(let time): (8, UInt32(time.minutes))
      case .once(let date):
        (0, UInt32(truncatingIfNeeded: Int(date.timeIntervalSince1970 / 60)))
      }
    let byte = { (shift: Int) in UInt8(truncatingIfNeeded: minute >> shift) }
    id = UUID(
      uuid: (
        0x57, 0x41, 0x4B, 0x45, byte(24), byte(16), byte(8), byte(0), 0x80, kind.rawValue, day, 0,
        0, 0, 0, 0
      ))
  }

  enum Kind: UInt8 { case wake, second, nap }

  /// Whether an alarm on iPhone's list was made here. No other is ever touched.
  public static func isOurs(_ id: UUID) -> Bool {
    let bytes = id.uuid
    return (bytes.0, bytes.1, bytes.2, bytes.3) == (0x57, 0x41, 0x4B, 0x45)
  }

  static func isNap(_ id: UUID) -> Bool { id.uuid.9 == Kind.nap.rawValue }
}

/// An alarm on iPhone's list, as iPhone gives it back.
public struct HeldAlarm: Hashable, Sendable {
  public let id: UUID
  /// Nil for one that waits for something else, such as a timer. To the second, however iPhone keeps it.
  public let rings: Rings?
  public let isRinging: Bool

  public init(id: UUID, rings: Rings?, isRinging: Bool = false) {
    self.id = id
    if case .once(let date) = rings {
      self.rings = .once(Date(timeIntervalSince1970: date.timeIntervalSince1970.rounded()))
    } else {
      self.rings = rings
    }
    self.isRinging = isRinging
  }
}

/// iPhone's alarms, as much of them as is needed.
public protocol AlarmClock: Sendable {
  /// Nil when nobody has been asked yet.
  func isAllowed() async -> Bool?
  /// Nil when iPhone gives no list.
  func held() async -> [HeldAlarm]?
  /// False when iPhone refused.
  func set(_ alarm: SetAlarm) async -> Bool
  func cancel(_ id: UUID) async
}
