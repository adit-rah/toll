import Foundation
import Promises

/// What was asked of the lock and isn't done yet, as it's kept until it is.
public struct LockAsked: Codable, Sendable, Equatable {
  public struct One: Codable, Sendable, Equatable {
    public var command: LockCommand
    /// When it was tapped.
    public var at: Date
    /// The night it was for, which in the morning is the one to come. Nil for what isn't about one.
    public var night: Span?
    /// How many openings have begun on it. An app that ends while it's at it begins again.
    public var tries: Int?

    public init(_ command: LockCommand, at: Date, night: Span? = nil, tries: Int? = nil) {
      (self.command, self.at, self.night, self.tries) = (command, at, night, tries)
    }
  }
  public var all: [One]
  public init(_ all: [One] = []) { self.all = all }

  private enum CodingKeys: CodingKey { case all }
  /// One that can't be read costs that one.
  public init(from decoder: any Decoder) throws {
    struct Unread: Decodable { init(from decoder: any Decoder) {} }
    var list = try decoder.container(keyedBy: CodingKeys.self).nestedUnkeyedContainer(forKey: .all)
    all = []
    while !list.isAtEnd {
      if let one = try? list.decode(One.self) {
        all.append(one)
      } else {
        _ = try list.decode(Unread.self)
      }
    }
  }

  /// Two openings that ended while they were at it are enough.
  private static let mostTries = 2

  /// What still means something, for an app that opens again.
  func due(at now: Date, _ lock: any StartingLock, in calendar: Calendar) -> [One] {
    let mind = lock.inMind()
    let next = mind?.status(at: now).span
    return all.filter { one in
      guard (one.tries ?? 0) < Self.mostTries else { return false }
      return one.isStillAbout(now, next: next, calendar) {
        mind?.notes.usual?.next(after: one.at, in: calendar)
      }
    }
  }
}

extension LockAsked.One {
  /// Past the night or the day it was for, it says nothing. Before it, it still counts.
  fileprivate func isStillAbout(
    _ now: Date, next: Span?, _ calendar: Calendar, itsNight: () -> Span?
  ) -> Bool {
    if command.isAboutToday { return calendar.isDate(at, inSameDayAs: now) }
    guard command.isAboutTonight else { return true }
    guard let night = night ?? itsNight() else {
      // Nothing was set to lock then, so all that's known is when it was said.
      return now.timeIntervalSince(at) < 12 * 3600
        && Night(containing: at, in: calendar) == Night(containing: now, in: calendar)
    }
    // Over, or done already and the lock is at the one after it.
    return now < night.unlock && (next.map { $0.lock < night.unlock } ?? true)
  }
}

extension LockCommand {
  /// It's about the night it was asked for, and means nothing after it.
  var isAboutTonight: Bool {
    switch self {
    case .lockLater, .turnIn, .tonight, .skipTonight, .useUsualTonight: true
    default: false
    }
  }
  /// The same for a daytime lock and its day.
  var isAboutToday: Bool {
    switch self {
    case .skipDaytimeToday, .unskipDaytime: true
    default: false
    }
  }
  /// The night it's for, on a lock that stands like this.
  func night(_ status: LockStatus) -> Span? {
    if case .tonight(let span) = self { return span }
    return isAboutTonight ? status.span : nil
  }
}

extension UsualHours {
  /// The first lock that isn't over by then.
  fileprivate func next(after now: Date, in calendar: Calendar) -> Span? {
    let today = Night(containing: now, in: calendar)
    return (0...7).lazy.compactMap { days -> Span? in
      let night = today.adding(days, in: calendar)
      return byWeekday[night.weekday(in: calendar)].flatMap {
        night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
      }
    }.first { $0.unlock > now }
  }
}
