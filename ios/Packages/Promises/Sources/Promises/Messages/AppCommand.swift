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
  /// "Don't ask again" about how free time went.
  case stopAskingAboutFreeTime
  /// The same, as a switch in Settings.
  case askAboutFreeTime(Bool)
  /// What they've said of it so far goes. The question comes as before.
  case forgetFreeTime
  case saveTask(id: UUID, text: String)
  case tick(UUID, Bool)
  case keepForTomorrow(UUID)
  case deleteTask(UUID)
  /// A time for a task, or none. With one, it goes into iPhone's Reminders.
  case remind(UUID, TimeOfDay?)
  case iWentOutside
}

/// What someone wrote for tomorrow. Nothing reads it but them.
public struct TomorrowsTask: Codable, Sendable, Equatable, Identifiable {
  public let id: UUID
  public var text: String
  public var night: Night
  public var done: Bool
  public var time: TimeOfDay?

  public init(
    id: UUID, text: String, night: Night, done: Bool = false, time: TimeOfDay? = nil
  ) {
    self.time = time
    self.id = id
    self.text = text
    self.night = night
    self.done = done
  }
}
