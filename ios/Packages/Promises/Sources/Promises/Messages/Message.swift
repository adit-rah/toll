import Foundation

/// Words someone will see, and what VoiceOver says when that differs. Made only in a words file, with
/// times and counts filled in, so every sentence can be read before it ships.
public struct Phrase: Codable, Sendable, Hashable {
  public let text: String
  public let spoken: String?
  /// Fewer words, drawn at the accessibility sizes. VoiceOver still says it all.
  public let large: String?

  public init(_ text: String, spoken: String? = nil, large: String? = nil) {
    self.text = text
    self.spoken = spoken
    self.large = large
  }

  public var voice: String { spoken ?? text }
  public func drawn(atLargeText: Bool) -> String { atLargeText ? large ?? text : text }
}

/// Something the app would like to say. It can't be drawn or sent until the safety check approves it.
public struct Message: Codable, Sendable, Equatable, Identifiable {
  /// Which kind, such as "last-coffee". Limits and "not again" are kept by this.
  public let id: String
  public let rank: Rank
  public let title: Phrase
  public let detail: Phrase?
  /// At most two.
  public let buttons: [Button]
  /// It's true from then until then. A widget can draw it up to 60 minutes late.
  public let shows: DateInterval
  public let topics: Set<Topic>
  /// Where a tap that isn't on a button goes. The page that shows the same thing.
  public let opens: PageID
  /// A friend's window beside their note.
  public let from: FriendWindow?

  public init(
    id: String, rank: Rank, title: Phrase, detail: Phrase? = nil, buttons: [Button] = [],
    shows: DateInterval, topics: Set<Topic> = [], opens: PageID = .tonight,
    from: FriendWindow? = nil
  ) {
    self.id = id
    self.rank = rank
    self.title = title
    self.detail = detail
    self.buttons = buttons
    self.shows = shows
    self.topics = topics
    self.opens = opens
    self.from = from
  }

  public struct Button: Codable, Sendable, Equatable {
    public let label: Phrase
    public let command: AppCommand

    public init(_ label: Phrase, _ command: AppCommand) {
      self.label = label
      self.command = command
    }
  }

  /// When two compete, the first here wins.
  public enum Rank: Int, Codable, Sendable, Comparable, CaseIterable {
    case broken, skipped, paused, away, locked, unlocked, night, waking, morning, question, freeTime
    case plan, lastHour, lockTime

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
  }

  /// What it's about, so the safety check can remove it without reading its words.
  public enum Topic: String, Codable, Sendable, CaseIterable {
    case lockFault, lockTime, sleepTimes, sleepLength, comparison, nap, earlierLock, test,
      planChange
    case suggestion, question, reminder, health, driving, friends, windows
    /// Being told to get out of bed, which a health answer takes away.
    case getUp
    /// Something they set up themselves, such as being asked each day when they'll sleep. It's never
    /// advice, so no situation keeps it from them for being a question or a reminder.
    case theyAsked
    /// An offer about tonight and nothing after it, so it isn't a lasting change.
    case tonightOnly
    /// Gives back a later night they had. Its second line says when they fall asleep.
    case goingBack
  }
}

/// A message that may be drawn or sent. Only the safety check makes one: it imports this module with
/// `@_spi(SafetyCheck)`, and CI fails if anything else does.
public struct ApprovedMessage: Sendable, Equatable {
  public let message: Message
  @_spi(SafetyCheck) public init(_ message: Message) { self.message = message }
}

public protocol SafetyChecking: Sendable {
  /// Nil removes it. It can also swap in another, such as the driving line before a short night.
  func check(_ message: Message, for situation: Situation, at now: Date) -> ApprovedMessage?
}
