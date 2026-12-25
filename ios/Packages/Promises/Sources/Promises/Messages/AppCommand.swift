import Foundation

/// Everything a button can do, wherever the button is. A widget tap, a notification and a Siri phrase
/// become the same command the app's own button sends.
public enum AppCommand: Codable, Sendable, Equatable {
  case lock(LockCommand)
  case plan(PlanCommand)
  case friends(FriendCommand)
  case window(WindowCommand)
  case evening(EveningCommand)
  case answer(message: String, MessageAnswer)
  case open(PageID)
  case own(OwnCommand)
  /// One kind of notification, by its recipe's or its switch's name, turned on or off in Settings.
  case turn(message: String, on: Bool)
}

/// Free time and tomorrow's tasks.
public enum EveningCommand: Codable, Sendable, Equatable {
  case addFreeTime(minutes: Int)
  case setFreeTime(from: TimeOfDay, to: TimeOfDay)
  case endFreeTime
  /// A timer, and nothing locks.
  case nap(minutes: Int)
  case endNap
  case freeTimeWas(wellSpent: Bool)
  case saveTask(id: UUID, text: String)
  case tick(UUID, Bool)
  case keepForTomorrow(UUID)
  case deleteTask(UUID)
  case iWentOutside
}

/// What someone wrote for tomorrow. Nothing reads it but them.
public struct TomorrowsTask: Codable, Sendable, Equatable, Identifiable {
  public let id: UUID
  public var text: String
  public var night: Night
  public var done: Bool

  public init(id: UUID, text: String, night: Night, done: Bool = false) {
    self.id = id
    self.text = text
    self.night = night
    self.done = done
  }
}
