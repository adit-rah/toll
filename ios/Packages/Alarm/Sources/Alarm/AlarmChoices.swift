import Foundation
import Promises

/// What the plan's alarm line can't hold: another time on weekends, one morning that's different, and
/// a nap.
public struct AlarmChoices: Codable, Sendable, Equatable {
  /// For the mornings after Friday and Saturday nights. Nil follows the plan.
  public var weekend: TimeOfDay?
  public var once: Once?
  /// When a nap ends.
  public var nap: Date?

  public init(weekend: TimeOfDay? = nil, once: Once? = nil, nap: Date? = nil) {
    self.weekend = weekend
    self.once = once
    self.nap = nap
  }

  /// On a whole minute, as the page says it and an alarm rings, and never too short.
  public static func napEnds(_ minutes: Int, from now: Date) -> Date {
    let end = now.timeIntervalSince1970 / 60 + Double(minutes)
    return Date(timeIntervalSince1970: end.rounded(.up) * 60)
  }

  public struct Once: Codable, Sendable, Equatable {
    /// The night before that morning.
    public let night: Night
    /// Nil is no alarm that morning.
    public let time: TimeOfDay?
    /// So that the newer of two choices about one morning wins.
    public let chosen: Date

    public init(_ night: Night, _ time: TimeOfDay?, chosen: Date = .distantPast) {
      self.night = night
      self.time = time
      self.chosen = chosen
    }
  }
}

public enum AlarmCommand: Codable, Sendable, Equatable {
  /// Nil follows the plan again.
  case weekends(TimeOfDay?)
  case once(Night, TimeOfDay?)

  static let part = "alarm"

  /// As a page sends it.
  public var sent: AppCommand? { (try? OwnCommand(Self.part, self)).map { .own($0) } }
}

extension OwnKey where Value == AlarmChoices {
  public static var alarm: Self { .init("alarm") }
}

extension OwnState {
  /// Whoever carries out commands gives every one to this, then updates the alarms. False when the
  /// command changes no alarm.
  public mutating func keepAlarm(_ command: AppCommand, at now: Date) -> Bool {
    var choices = self[.alarm] ?? AlarmChoices()
    switch command {
    case .own(let own):
      switch own.read(as: AlarmCommand.self, for: AlarmCommand.part) {
      case .weekends(let time):
        choices.weekend = time
        choices.once = nil
      case .once(let night, let time): choices.once = .init(night, time, chosen: now)
      case nil: return false
      }
    // About every morning, so it's the newest word on those chosen before too.
    case .plan(.setLine(.alarm, _, _)), .plan(.remove(.alarm)), .plan(.add(.alarm)):
      choices.weekend = nil
      choices.once = nil
    case .evening(.nap(let minutes)): choices.nap = AlarmChoices.napEnds(minutes, from: now)
    case .evening(.endNap): choices.nap = nil
    default: return false
    }
    self[.alarm] = choices
    return true
  }
}
