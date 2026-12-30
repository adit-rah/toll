import Foundation

/// All that the Friends pages, the widget and a friend's notification are given, at one moment. Nothing
/// here says when something came, whether a friend opened anything, or that they're up, and no field
/// that could may be added.
public struct FriendsNow: Sendable, Equatable {
  public enum Place: Sendable, Equatable {
    /// Never used, or turned off. Nothing talks to a server.
    case off
    /// This version of the app has no post office to write through. Nothing is asked for, kept or
    /// sent, and no page offers what would need one.
    case unreachable
    /// There is a list and it can't be read just now. That's never "no friends".
    case unread
    /// Waiting for iCloud to bring this person's keys. They can say to start fresh.
    case looking
    /// On another of this person's iPhones.
    case elsewhere
    case here
  }

  /// Someone asked to turn in at the same time. A moment, because two friends may be in two zones.
  public struct TurnIn: Codable, Sendable, Equatable {
    public enum Stage: String, Codable, Sendable {
      /// This person asked, and nothing has come back. It looks the same whatever the reason.
      case asked
      /// The friend asks.
      case theyAsk
      /// Both said yes. Each phone locks by itself.
      case agreed
      case notTonight
    }
    public let friend: UUID
    public let at: Date
    public let stage: Stage

    public init(friend: UUID, at: Date, stage: Stage) {
      self.friend = friend
      self.at = at
      self.stage = stage
    }
  }

  /// A window lent for tonight, or given for good.
  public struct Present: Sendable, Equatable, Identifiable {
    public let id: String
    public let friend: UUID
    public let window: WindowID
    /// Apple's receipt for a gift that's still to be checked. Nil once it has been, and for a window
    /// that's lent.
    public let receipt: Data?

    public init(id: String, friend: UUID, window: WindowID, receipt: Data? = nil) {
      self.id = id
      self.friend = friend
      self.window = window
      self.receipt = receipt
    }
  }

  /// A link nobody has answered.
  public struct Invited: Sendable, Equatable, Identifiable {
    public let id: String
    /// What this person calls whoever it's for.
    public let name: String
    /// To share again. Nil once it has ended.
    public let link: URL?
    /// It can't be answered any more: 7 days went by, or someone was removed.
    public let hasEnded: Bool

    public init(id: String, name: String, link: URL? = nil, hasEnded: Bool) {
      self.id = id
      self.name = name
      self.link = link
      self.hasEnded = hasEnded
    }
  }

  /// What a link that was opened is.
  public enum Joining: Sendable, Equatable {
    /// Someone's window, as it is by their clock. The page asks for a name, and hangs one next to it.
    case window(URL, FriendWindow)
    /// This person made it.
    case ownLink
    case alreadyFriends(UUID)
    /// There's no room for one more.
    case full
    case notALink
  }

  public var place: Place
  /// In this person's order, those gone quiet included.
  public var friends: [Friend]
  /// The list broke, and these came back from iCloud without their names. Someone this person took
  /// down could be among them, so until each is kept or removed there's nobody in `friends`, nothing
  /// is sent, and no note is heard.
  public var toCheck: [Friend]
  /// Those in `toCheck` too.
  public var windows: [UUID: FriendWindow]
  /// The newest note from each friend that still shows, without "Go to bed".
  public var notes: [UUID: Note]
  /// Who says go to bed, the newest first. Gone once answered, and by the morning.
  public var goToBed: [UUID]
  public var turnIns: [TurnIn]
  public var lent: Present?
  /// Given for good, and not hung or put away yet.
  public var gifts: [Present]
  /// Every gift that ever came, with its receipt. They were paid for, so they stay whatever becomes of
  /// the friend.
  public var allGifts: [Present]
  public var invited: [Invited]
  /// Links of others that this person answered, and that ended before anything came back. Those
  /// windows are gone. Never say that nobody answered: it may never have arrived.
  public var unanswered: [Invited]
  /// Friends whose window went up and who haven't been shown yet.
  public var justHung: [UUID]
  /// The first friend ever brings each of the two one more window, once.
  public var mayChooseWindow: Bool
  /// Someone who was taken down has answered a link, under the name that link was for. They're told
  /// nothing, and nothing of theirs shows. After `listWasLost` it can be anyone.
  public var wantsBack: [Invited]
  /// This iPhone doesn't know who was taken down before, so everyone who answers a link is asked about.
  public var listWasLost: Bool
  /// What this person has said to each friend for the night or the day it is now.
  public var said: [UUID: [Note]]
  /// What came of the last `invite`, until `doneWithLink`.
  public var newLink: InviteAnswer?
  /// The link that was opened, until it's answered or `doneWithLink`.
  public var joining: Joining?
  /// 20 windows and waiting links together.
  public var isFull: Bool
  /// False from midnight to 5:00 am, when nothing goes to a friend.
  public var mayWrite: Bool
  /// Something of theirs is waiting for the internet. Until it's gone, nothing says "sent".
  public var isOffline: Bool
  /// Friends something is still being sent to. Nothing says "sent" of it yet either.
  public var stillSending: Set<UUID>
  /// Something written to them never left, and its evening is over.
  public var unsent: Set<UUID>
  /// The last thing asked for couldn't be saved: the iPhone is full. Nothing of it was done.
  public var wasNotSaved: Bool
  public var settings: FriendSettings

  public init(
    place: Place = .off, friends: [Friend] = [], toCheck: [Friend] = [],
    windows: [UUID: FriendWindow] = [:],
    notes: [UUID: Note] = [:], goToBed: [UUID] = [], turnIns: [TurnIn] = [], lent: Present? = nil,
    gifts: [Present] = [], allGifts: [Present] = [], invited: [Invited] = [],
    unanswered: [Invited] = [],
    justHung: [UUID] = [], mayChooseWindow: Bool = false, wantsBack: [Invited] = [],
    listWasLost: Bool = false, said: [UUID: [Note]] = [:],
    newLink: InviteAnswer? = nil, joining: Joining? = nil, isFull: Bool = false,
    mayWrite: Bool = true, isOffline: Bool = false, stillSending: Set<UUID> = [],
    unsent: Set<UUID> = [],
    wasNotSaved: Bool = false,
    settings: FriendSettings = .init()
  ) {
    self.place = place
    self.friends = friends
    self.toCheck = toCheck
    self.windows = windows
    self.notes = notes
    self.goToBed = goToBed
    self.turnIns = turnIns
    self.lent = lent
    self.gifts = gifts
    self.allGifts = allGifts
    self.invited = invited
    self.unanswered = unanswered
    self.justHung = justHung
    self.mayChooseWindow = mayChooseWindow
    self.wantsBack = wantsBack
    self.listWasLost = listWasLost
    self.said = said
    self.newLink = newLink
    self.joining = joining
    self.isFull = isFull
    self.mayWrite = mayWrite
    self.isOffline = isOffline
    self.stillSending = stillSending
    self.unsent = unsent
    self.wasNotSaved = wasNotSaved
    self.settings = settings
  }
}

public struct FriendSettings: Codable, Sendable, Equatable {
  /// Nil until they've made one.
  public var look: WindowLook?
  public var goodnight: Goodnight
  /// The hour they chose to share for "by itself". Never taken from the lock.
  public var goesOutAt: TimeOfDay
  /// "Friends can tell me to go to bed."
  public var mayTellMe: Bool
  /// "Show if it's day or night for me."
  public var sharesTimeZone: Bool
  public var showFirst: ShowFirst

  public init(
    look: WindowLook? = nil, goodnight: Goodnight = .whenITap,
    goesOutAt: TimeOfDay = TimeOfDay(23), mayTellMe: Bool = true, sharesTimeZone: Bool = true,
    showFirst: ShowFirst = .mostInTouch
  ) {
    self.look = look
    self.goodnight = goodnight
    self.goesOutAt = goesOutAt
    self.mayTellMe = mayTellMe
    self.sharesTimeZone = sharesTimeZone
    self.showFirst = showFirst
  }
}
