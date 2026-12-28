import Foundation

/// A friend's window, and the few things known about it. There's no field here for whether they're
/// awake, when they locked, or when a note was seen, and none may be added.
public struct Friend: Codable, Sendable, Equatable, Identifiable {
  public let id: UUID
  /// What this person calls them. Typed on this phone, kept on it, and never sent. Empty until they've
  /// typed one: pages and notifications then say "Friend".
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
  /// Nothing passes between them and this person, and they aren't told. Their window only follows the
  /// clock.
  public var isQuiet: Bool
  /// "Sam can tell me to go to bed."
  public var mayTellMe: Bool
  public var since: Night

  public init(
    id: UUID, name: String, look: WindowLook, timeZone: String?, goesOutAt: TimeOfDay? = nil,
    saidGoodnight: Night? = nil, pinned: Bool = false, isQuiet: Bool = false,
    mayTellMe: Bool = true, since: Night
  ) {
    self.id = id
    self.name = name
    self.look = look
    self.timeZone = timeZone
    self.goesOutAt = goesOutAt
    self.saidGoodnight = saidGoodnight
    self.pinned = pinned
    self.isQuiet = isQuiet
    self.mayTellMe = mayTellMe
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

/// What someone can do with friends. It changes this phone at once, and tells a friend's only what they
/// would see.
///
/// Nothing leaves this phone between midnight and 5:00 am, by this phone's clock: a note, an answer or
/// a new window that arrives at 3:00 am says that someone is awake. A note is refused then, and
/// everything else waits. The part that sends keeps to it, so no page has to remember.
public enum FriendCommand: Codable, Sendable, Equatable {
  // MARK: Being there

  /// Looks for this person's keys, and makes a box when they've none. For when they begin making a
  /// window: for someone new it takes a minute.
  case begin
  /// "Start fresh", after being told this phone is still looking.
  case startFresh
  /// "Use Friends on this iPhone?"
  case useHere
  /// Closes the box and erases it. The app then never talks to a server. Friends aren't told.
  case turnOff

  // MARK: Windows

  /// Makes a link for someone. The name is what this person calls them, and stays on this phone. What
  /// came of it is `FriendsNow.newLink`.
  case invite(String)
  /// A link was tapped. What it is comes in `FriendsNow.joining`, and nothing is answered yet.
  case openLink(URL)
  /// The new link was shared, or the opened one put away.
  case doneWithLink
  /// Answers a link. The name is what this person calls them, and stays on this phone.
  case acceptInvitation(URL, named: String, WindowLook)
  /// Ends a link nobody has answered, or puts away one that has ended.
  case endInvitation(String)
  /// Whether someone who was taken down, and has answered a link, comes back.
  case letBack(String, Bool)
  /// "Keep" for one of `FriendsNow.toCheck`, and what this person calls them. "Remove" is `takeDown`.
  case keep(UUID, named: String)
  case sawHung(UUID)
  case choseWindow
  case nameThem(UUID, String)
  case pin(UUID, Bool)
  case mayTell(UUID, Bool)
  /// Their copy of this window follows only the clock from now on. They aren't told.
  case goQuiet(UUID)
  case hearAgain(UUID)
  case takeDown(UUID)

  // MARK: Notes

  case send(Note, to: UUID)
  /// "Not yet", or apps are locked. Nobody is told.
  case doneWithGoToBed(UUID)
  case askToTurnIn(at: Date, with: UUID)
  case answerTurnIn(with: UUID, yes: Bool)
  case doneWithTurnIn(UUID)
  case lend(WindowID, to: UUID)
  case give(WindowID, receipt: Data, to: UUID)
  /// It has been hung or put away. Nobody is told which.
  case doneWithPresent(String)
  /// This iPhone has checked a gift's receipt, so it's kept no longer. False when Apple didn't sign
  /// it, and then the gift goes too.
  case checkedGift(String, isReal: Bool)

  // MARK: Settings

  case setLook(WindowLook)
  case sayGoodnight(Goodnight)
  /// The hour for "by itself", chosen for this.
  case goOutAt(TimeOfDay)
  /// "Friends can tell me to go to bed."
  case mayTellMeToGoToBed(Bool)
  case showFirst(ShowFirst)
  case shareTimeZone(Bool)
}

public enum Goodnight: String, Codable, Sendable, CaseIterable {
  case whenITap
  /// An hour they chose is sent once, and the light goes out by the clock. Nothing is sent at night.
  case byItself
  case never
}

/// What came of asking for a link.
public enum InviteAnswer: Sendable, Equatable {
  /// It holds the look of the window, and the rest after the `#`, which no server sees. No name.
  case link(URL)
  case full
  /// It's between midnight and 5:00 am.
  case byDay
  case offline
  /// The iPhone is full, so nothing was made.
  case notSaved
  /// Friends isn't on this phone: `FriendsNow.place` says why.
  case notHere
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
  func now(at now: Date) -> FriendsNow
  func window(of friend: Friend, at now: Date) -> FriendWindow
  /// The newest note from today that still shows.
  func note(at now: Date) -> (from: Friend, Note)?
  /// False when it can't be done, or couldn't be saved.
  func send(_ command: FriendCommand, at now: Date) async -> Bool
  /// Takes in what has come and sends what's waiting. When the app opens or iPhone wakes it.
  func lookAgain(at now: Date) async
}
