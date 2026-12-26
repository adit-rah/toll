import Foundation

/// What the Friends part leaves for its widget, which can't load Friends. It's removed before a
/// change that takes someone away and written after, and there's none while friends can't be read,
/// so no file shows nobody and never an old list. It holds names, so it stays out of backups.
/// Nothing in it says when anyone was up: no time of a goodnight, of a note or of a lock.
public struct FriendsWidgetNote: Codable, Sendable, Equatable {
  public static let form = 1
  public static let name = "friends-widget.json"
  public static let file = "kept/" + name
  /// What iPhone knows the widget by: the `kind` it gives itself.
  public static let widget = "friends"

  public struct Entry: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public let name: String
    public let look: WindowLook
    public let timeZone: String?
    public let goesOutAt: TimeOfDay?
    public let saidGoodnight: Night?
    public let pinned: Bool
    public let note: Shown?
    /// They say go to bed, until this moment.
    public let goToBedUntil: Date?

    public init(
      id: UUID, name: String, look: WindowLook, timeZone: String? = nil,
      goesOutAt: TimeOfDay? = nil, saidGoodnight: Night? = nil, pinned: Bool = false,
      note: Shown? = nil, goToBedUntil: Date? = nil
    ) {
      self.id = id
      self.name = name
      self.look = look
      self.timeZone = timeZone
      self.goesOutAt = goesOutAt
      self.saidGoodnight = saidGoodnight
      self.pinned = pinned
      self.note = note
      self.goToBedUntil = goToBedUntil
    }
  }

  /// A note that still shows, and the moment it stops.
  public struct Shown: Codable, Sendable, Equatable {
    public let note: Note
    public let until: Date

    public init(_ note: Note, until: Date) {
      self.note = note
      self.until = until
    }
  }

  public let form: Int
  /// In the person's order, as the app has them.
  public let friends: [Entry]

  /// Nil unless friends are on this iPhone and readable, or their place is still being looked for,
  /// when the page shows them too. Someone gone quiet keeps their window,
  /// following the clock: taking it away would tell whoever saw both phones.
  public init?(_ now: FriendsNow, noteUntil: [UUID: Date], goToBedUntil: [UUID: Date]) {
    guard now.place == .here || now.place == .looking else { return nil }
    form = Self.form
    friends = now.friends.map { friend in
      let quiet = friend.isQuiet
      let note = now.notes[friend.id].flatMap { note in
        noteUntil[friend.id].map { Shown(note, until: $0) }
      }
      return Entry(
        id: friend.id, name: friend.name, look: friend.look, timeZone: friend.timeZone,
        goesOutAt: friend.goesOutAt, saidGoodnight: quiet ? nil : friend.saidGoodnight,
        pinned: friend.pinned, note: quiet ? nil : note,
        goToBedUntil: quiet || !now.goToBed.contains(friend.id) ? nil : goToBedUntil[friend.id])
    }
  }
}
