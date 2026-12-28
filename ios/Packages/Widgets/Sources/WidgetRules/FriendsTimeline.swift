import Foundation
import Promises

/// The Friends widget drawn ahead: a card for each moment at which what it shows changes.
public enum FriendsTimeline {
  public struct Entry: Sendable, Equatable {
    public let at: Date
    public let card: FriendsCard
  }

  public static func make(
    _ note: FriendsWidgetNote?, places: Int, chosen: UUID? = nil, locked: Bool = false,
    mayLock: DateInterval? = nil,
    from now: Date, in calendar: Calendar, usual: UsualHours?, words: FriendsWords
  ) -> (entries: [Entry], again: Date) {
    let end = now.addingTimeInterval(Numbers.ahead)
    var entries: [Entry] = []
    var moments = moments(note?.friends ?? [], places: places, now, end, calendar, usual)
    // The button comes and goes at the minute.
    let edges = [mayLock?.start, mayLock.map { $0.end.addingTimeInterval(1) }].compactMap { $0 }
    moments = Set(moments + edges.filter { $0 > now && $0 < end }).sorted()
    for at in moments {
      var card = FriendsCard.make(
        note, places: places, chosen: chosen, locked: locked, mayLock: mayLock, at: at,
        in: calendar, usual: usual,
        words: words)
      // Whether the apps are locked is only known now, so no later card offers to say otherwise.
      if at > now, let asked = card.goToBed, locked {
        card.goToBed = .init(friend: asked.friend, says: asked.says, line: asked.line, button: nil)
      }
      if entries.last?.card != card { entries.append(Entry(at: at, card: card)) }
    }
    // With no new drawing by then, nothing on it could still be taken for the hour it is.
    entries.append(Entry(at: end, card: FriendsCard()))
    return (entries, end)
  }

  /// Every quarter hour, which is where every zone's hours turn, and each moment something is known
  /// to change.
  private static func moments(
    _ friends: [FriendsWidgetNote.Entry], places: Int, _ now: Date, _ end: Date,
    _ calendar: Calendar, _ usual: UsualHours?
  ) -> [Date] {
    let quarter: TimeInterval = 15 * 60
    let first = (now.timeIntervalSinceReferenceDate / quarter).rounded(.down) * quarter + quarter
    var moments = stride(from: first, to: end.timeIntervalSinceReferenceDate, by: quarter).map {
      Date(timeIntervalSinceReferenceDate: $0)
    }
    moments += FriendTurns.changes(
      friends, places: places, from: now, to: end, in: calendar, usual: usual)
    for friend in friends {
      guard let out = friend.goesOutAt else { continue }
      var there = calendar
      if let zone = friend.timeZone.flatMap(TimeZone.init(identifier:)) { there.timeZone = zone }
      for day in 0...1 {
        let date = there.date(byAdding: .day, value: day, to: now) ?? now
        if let at = there.date(bySettingHour: out.hour, minute: out.minute, second: 0, of: date) {
          moments.append(at)
        }
      }
    }
    return [now] + Set(moments.filter { $0 > now && $0 < end }).sorted()
  }
}
