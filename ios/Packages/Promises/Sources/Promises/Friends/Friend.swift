import Foundation

/// A friend's window, and the few things known about it. There's no field here for whether they're
/// awake, when they locked, or when a note was seen, and none may be added.
public struct Friend: Codable, Sendable, Equatable, Identifiable {
  public let id: UUID
  /// What this person calls them. Typed on this phone, kept on it, and never sent.
  public var name: String
  public var look: WindowLook
  /// Their clock. Nil if they've switched off sharing it.
  public var timeZone: String?
  /// The hour their light goes out "by itself", sent once. Nil unless they chose that.
  public var goesOutAt: TimeOfDay?
  /// The night of their last goodnight. The night, never the moment.
  public var saidGoodnight: Night?
  /// Always shows on the widget.
  public var pinned: Bool
  public var since: Night

  public init(
    id: UUID, name: String, look: WindowLook, timeZone: String?, goesOutAt: TimeOfDay? = nil,
    saidGoodnight: Night? = nil, pinned: Bool = false, since: Night
  ) {
    self.id = id
    self.name = name
    self.look = look
    self.timeZone = timeZone
    self.goesOutAt = goesOutAt
    self.saidGoodnight = saidGoodnight
    self.pinned = pinned
    self.since = since
  }
}

public struct WindowLook: Codable, Sendable, Equatable {
  public var window: WindowID
  public var shape: Shape
  public var frame: Frame

  public init(window: WindowID, shape: Shape, frame: Frame) {
    self.window = window
    self.shape = shape
    self.frame = frame
  }

  public enum Shape: String, Codable, Sendable, CaseIterable { case plain, panes, arch, round }
  public enum Frame: String, Codable, Sendable, CaseIterable {
    case night, white, wood, blue, red, green
  }
}

/// All that drawing a friend's window is given. After midnight there it's always `.night`, whatever
/// has or hasn't arrived.
public struct FriendWindow: Codable, Sendable, Equatable {
  public enum Hour: String, Codable, Sendable, CaseIterable { case morning, day, evening, night }
  public let look: WindowLook
  public let hour: Hour
  public let lightIsOn: Bool

  public init(look: WindowLook, hour: Hour, lightIsOn: Bool) {
    self.look = look
    self.hour = hour
    self.lightIsOn = lightIsOn && hour != .night
  }
}

/// The notes people can send. Nobody types, so nobody can write something cruel.
public enum Note: String, Codable, Sendable, CaseIterable {
  case goodnight, goToBed, goodMorning, bigDay, sleepIn, talkTomorrow
}

///
/// Nothing leaves this phone between midnight and 5:00 am, by this phone's clock: a note, an answer or
/// a new window that arrives at 3:00 am says that someone is awake. It waits for the morning, or is
/// dropped if it was about the night. The part that sends keeps to it, so no page has to remember.
public enum FriendCommand: Codable, Sendable, Equatable {
  case acceptInvitation(URL, WindowLook)
  case send(Note, to: UUID)
  case askToTurnIn(at: TimeOfDay, with: UUID)
  case answerTurnIn(with: UUID, yes: Bool)
  case lend(WindowID, to: UUID)
  case pin(UUID, Bool)
  case rename(UUID, String)
  /// Their copy of this window follows only the clock from now on. They aren't told.
  case goQuiet(UUID)
  case takeDown(UUID)
  case setLook(WindowLook)
  case sayGoodnight(Goodnight)
  /// "Friends can tell me to go to bed."
  case mayTellMeToGoToBed(Bool)
  case showFirst(ShowFirst)
  case shareTimeZone(Bool)
  /// Closes the box and erases it. The app then never talks to a server.
  case turnOff
}

public enum Goodnight: String, Codable, Sendable, CaseIterable {
  case whenITap
  /// The usual lock hour is sent once, and the light goes out by the clock. Nothing is sent at night.
  case byItself
  case never
}

/// Who comes first in the widget. Only this person ever sees it.
public enum ShowFirst: Codable, Sendable, Equatable {
  case mostInTouch
  case myOrder([UUID])
}

public protocol FriendsPart: Sendable {
  /// In the order this person sees them. The order is theirs alone.
  func friends(at now: Date) -> [Friend]
  func myLook() -> WindowLook?
  func goodnight() -> Goodnight
  func showFirst() -> ShowFirst
  /// A link to send. It holds the look of the window, and the rest after the `#`, which no server sees.
  func invitation(at now: Date) async -> URL?
  func window(of friend: Friend, at now: Date) -> FriendWindow
  /// The newest note from today that still shows.
  func note(at now: Date) -> (from: Friend, Note)?
  func send(_ command: FriendCommand, at now: Date) async -> Bool
  /// The lock says a goodnight may go now: the 10 seconds to undo have passed.
  func goodnightMayGo(at now: Date) async
}
