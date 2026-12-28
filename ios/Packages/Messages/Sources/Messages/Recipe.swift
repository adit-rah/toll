import Foundation
import Promises

/// One message: what it needs, when it shows, its rank and limit, its words, picture and buttons,
/// and what it's about, which is all the safety check reads.
public struct Recipe: Sendable {
  /// Where it can appear.
  public enum Surface: Sendable {
    /// The one line on the widget and the home screen.
    case line
    /// The home screen's card. One card or question a day.
    case card
    case question
    case notification
    /// A notification a friend's note asks for. It has its own limit.
    case friend
  }

  public enum Need: Sendable {
    case appsUnlocked
    case lockWillRun
    case planLine(PlanLineKind)
    case fact(@Sendable (Facts, Date) -> Bool)
    case allowed(SystemQuestion)
  }

  /// Which count a notification goes in.
  public enum Slot: String, Codable, Sendable {
    case day, night, friend
    /// Something is wrong with the lock. It doesn't count toward a limit.
    case uncounted
  }

  public enum OffSwitch: String, Codable, Sendable, CaseIterable {
    case reminderBeforeLock, weeklyReview, questionsAboutYourTime, suggestedTimes, friendNotes,
      friendGoToBed, askAboutTheApp, cards, planLines
    /// The lock's own state and its faults. Only iPhone's settings can silence them.
    case onlyiPhone
  }

  public enum Picture: Sendable { case window, dimmed, none }

  public let id: String
  public let surfaces: Set<Surface>
  public let rank: Message.Rank
  public let topics: Set<Message.Topic>
  public let off: OffSwitch
  public let picture: Picture
  /// At least this many days apart. Nil is whenever it's true.
  public let everyDays: Int?
  public let slot: Slot
  /// It asks for something, so going unanswered counts.
  public let asks: Bool
  public let needs: [Need]
  /// The page a tap goes to.
  public let opens: PageID
  public let shows: @Sendable (Context) -> DateInterval?
  public let words: @Sendable (Context) -> (title: String, detail: String?)?
  public let buttons: @Sendable (Context) -> [Message.Button]

  public init(
    _ id: String, _ surfaces: Set<Surface>, rank: Message.Rank, about topics: Set<Message.Topic>,
    off: OffSwitch, picture: Picture = .window, everyDays: Int? = nil, slot: Slot = .day,
    asks: Bool = false, needs: [Need] = [], opens: MessagePage = .tonight,
    shows: @escaping @Sendable (Context) -> DateInterval?,
    words: @escaping @Sendable (Context) -> (title: String, detail: String?)?,
    buttons: @escaping @Sendable (Context) -> [Message.Button] = { _ in [] }
  ) {
    self.id = id
    self.surfaces = surfaces
    self.rank = rank
    self.topics = topics
    self.off = off
    self.picture = picture
    self.everyDays = everyDays
    self.slot = slot
    self.asks = asks
    self.needs = needs
    self.opens = opens.id
    self.shows = shows
    self.words = words
    self.buttons = buttons
  }

  /// A question about them. A change offered for their lock, the health check in front of one and
  /// Sunday's line aren't counted against the week.
  var countsInTheWeek: Bool {
    surfaces.contains(.question) && !id.hasPrefix("offer-")
      && id != Recipe.healthCheck.id && id != Recipe.reviewLine.id && id != Recipe.stillIll.id
  }

  /// The message for this moment, before the safety check. Nil when it has nothing to say.
  func message(in context: Context) -> Message? {
    guard needs.allSatisfy({ context.meets($0) }), let when = shows(context),
      let said = words(context)
    else { return nil }
    let name = context.friend.map { "\(id).\($0.id.uuidString)" } ?? id
    return Message(
      id: name, rank: rank, title: Phrase(said.title),
      detail: said.detail.map { Phrase($0) }, buttons: Array(buttons(context).prefix(2)),
      shows: when, topics: topics, opens: opens, from: context.friendWindow)
  }
}

extension Message.Button {
  static func say(_ label: String, _ command: AppCommand) -> Self { .init(Phrase(label), command) }
  static func open(_ label: String, _ page: MessagePage) -> Self {
    say(label, .open(page.id))
  }
}
