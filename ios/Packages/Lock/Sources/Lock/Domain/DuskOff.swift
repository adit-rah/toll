import Foundation

/// Dusk turned off by the person from Settings (D141): from `since` until `until`, or with none
/// until they turn it back on. Nothing locks while it holds, and a night that starts then is off:
/// not missed, no star, no free night.
public struct DuskOff: Codable, Hashable, Sendable {
  /// The lengths Settings offers.
  public enum Length: String, CaseIterable, Sendable {
    /// Back on when tonight's lock would end, so the next night locks.
    case tonight
    /// Back on when the night `off.weekNights` nights on would end.
    case week
    /// Only "Turn on" ends it.
    case untilOn
  }

  public var since: Date
  /// When it comes back on by itself; nil: only when turned on.
  public var until: Date?
  /// When it stopped holding: `until`, once a reconcile passed it, or the turn on, moved back to
  /// the start of a night under way then, so that night counts as on. Nil while it holds.
  public var ended: Date?

  public init(since: Date, until: Date?, ended: Date? = nil) {
    self.since = since
    self.until = until
    self.ended = ended
  }

  /// Not ended by a reconcile or a turn on. The engine reads this, not the clock, so a clock set
  /// forward past `until` can't end it: only a reconcile by real time does (D130).
  public var inForce: Bool { ended == nil }

  /// When it stopped or will stop holding; nil while it holds with no end.
  public var end: Date? { ended ?? until }

  /// In force and `until` not reached by `now`: what screens say.
  public func holds(at now: Date) -> Bool {
    inForce && until.map { now < $0 } ?? true
  }

  /// It held at `date`: a night whose bed came then was off.
  public func covers(_ date: Date) -> Bool {
    date >= since && end.map { date < $0 } ?? true
  }
}

extension Array where Element == DuskOff {
  /// Some turn off held at `date`.
  public func covers(_ date: Date) -> Bool { contains { $0.covers(date) } }

  /// The one in force, if any.
  public var inForce: DuskOff? { last { $0.inForce } }

  /// As of `now`: one still holding is taken to end then, for counting what's ahead as if it were
  /// turned on now.
  public func closed(at now: Date) -> [DuskOff] {
    map { off in
      guard off.end == nil else { return off }
      return DuskOff(since: off.since, until: off.until, ended: Swift.max(off.since, now))
    }
  }
}
