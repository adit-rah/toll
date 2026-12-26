import Foundation
import Promises

/// The Friends widget at one moment: all it's drawn from. Each window is worked out from the friend's
/// own clock, by the one rule the app uses, so nothing here can say that anyone is up.
public struct FriendsCard: Sendable, Equatable {
  public struct Tile: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let name: String
    public let window: FriendWindow
    /// "Evening there."
    public let there: String
    /// How far their clock is from this phone's, in seconds, and the hour it shows: what the small
    /// one needs to draw their sky.
    public let ahead: Int
    public let hourThere: Int
  }

  /// Someone says go to bed.
  public struct GoToBed: Sendable, Equatable {
    public let friend: Tile
    public let says: String
    public let line: String
    /// Nil unless the app said a friend's lock may be offered now, and apps aren't locked already.
    public let button: String?
  }

  public var tiles: [Tile] = []
  public var goToBed: GoToBed?
  /// Said when there's nobody to show.
  public var empty: String?

  public init(tiles: [Tile] = [], goToBed: GoToBed? = nil, empty: String? = nil) {
    self.tiles = tiles
    self.goToBed = goToBed
    self.empty = empty
  }

  public var voice: String {
    if let goToBed { return "\(goToBed.says). \(goToBed.line)" }
    return empty ?? tiles.map { "\($0.name). \($0.there)." }.joined(separator: " ")
  }

  public static func make(
    _ note: FriendsWidgetNote?, places: Int, chosen: UUID? = nil, locked: Bool = false,
    mayLock: DateInterval? = nil,
    at now: Date, in calendar: Calendar, usual: UsualHours?, words: FriendsWords
  ) -> FriendsCard {
    let friends = note.flatMap { $0.form == FriendsWidgetNote.form ? $0.friends : nil } ?? []
    guard !friends.isEmpty else { return FriendsCard(empty: words.hangOne.text) }
    func tile(_ friend: FriendsWidgetNote.Entry) -> Tile {
      var there = calendar
      if let zone = friend.timeZone.flatMap(TimeZone.init(identifier:)) { there.timeZone = zone }
      let window = FriendWindow.seen(
        look: friend.look, timeZone: friend.timeZone, goesOutAt: friend.goesOutAt,
        saidGoodnight: friend.saidGoodnight, at: now, calendar: calendar)
      return Tile(
        id: friend.id, name: friend.name.isEmpty ? words.friend.text : friend.name,
        window: window, there: words.there(window.hour).text,
        ahead: there.timeZone.secondsFromGMT(for: now)
          - calendar.timeZone.secondsFromGMT(for: now),
        hourThere: there.component(.hour, from: now))
    }
    if places > 1,
      let asking = friends.filter({ $0.goToBedUntil.map { now < $0 } == true })
        .max(by: { ($0.goToBedUntil ?? now) < ($1.goToBedUntil ?? now) })
    {
      let friend = tile(asking)
      return FriendsCard(
        goToBed: GoToBed(
          friend: friend, says: words.says(friend.name).text, line: words.goToBed.text,
          button: locked || mayLock?.contains(now) != true ? nil : words.lockNow.text))
    }
    if places == 1, let chosen, let friend = friends.first(where: { $0.id == chosen }) {
      return FriendsCard(tiles: [tile(friend)])
    }
    let shown = FriendTurns.shown(
      friends, places: places, at: now, in: calendar, usual: usual)
    return FriendsCard(tiles: shown.map(tile))
  }
}
