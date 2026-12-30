import Foundation
import Promises
import SavedFiles

/// What was asked of the lock and isn't done yet, as it's kept until it is.
public struct LockAsked: Codable, Sendable, Equatable {
  public struct One: Codable, Sendable, Equatable {
    public var command: LockCommand
    /// When it was tapped.
    public var at: Date
    /// How many openings ended while the lock was at it. After two it's left out, and they're told.
    public var tries: Int?
    /// Why the lock didn't do it, until a page has said so.
    public var no: LockAnswer.Refusal?

    public init(
      _ command: LockCommand, at: Date, tries: Int? = nil, no: LockAnswer.Refusal? = nil
    ) {
      (self.command, self.at, self.tries, self.no) = (command, at, tries, no)
    }
  }
  public var all: [One]
  /// The version of the app that someone had last opened when this was written.
  public var openedBy: String?
  public init(_ all: [One] = [], openedBy: String? = nil) {
    (self.all, self.openedBy) = (all, openedBy)
  }

  /// One that can't be read costs that one.
  public init(from decoder: any Decoder) throws {
    struct Maybe: Decodable {
      let one: One?
      init(from decoder: any Decoder) { one = try? One(from: decoder) }
    }
    let fields = try decoder.container(keyedBy: CodingKeys.self)
    all = try fields.decode([Maybe].self, forKey: .all).compactMap(\.one)
    openedBy = try? fields.decodeIfPresent(String.self, forKey: .openedBy)
  }
  private enum CodingKeys: CodingKey { case all, openedBy }

  /// An older version was opened after this was written, which may know nothing of the file. What they
  /// chose there is newer. A newer version knows the file, so what it left there is still to be done.
  func isOlder(than openedBefore: String?) -> Bool {
    Self.isVersion(openedBefore, before: openedBy)
  }

  static func isVersion(_ one: String?, before other: String?) -> Bool {
    guard let one = one.flatMap(numbers), let other = other.flatMap(numbers) else { return false }
    return one.lexicographicallyPrecedes(other)
  }

  /// Nil for a version that can't be told older from newer.
  private static func numbers(_ version: String) -> [Int]? {
    let parts = version.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
    guard !parts.contains(nil) else { return nil }
    // "82.0" is "82".
    return Array(parts.compactMap(\.self).reversed().drop { $0 == 0 }.reversed())
  }
}

extension LockAsked.One {
  /// Two openings that ended while the lock was at it are enough.
  var isGivenUp: Bool { (tries ?? 0) >= 2 }

  /// What there is to say now of one that the lock wouldn't do. Nil when it's as they asked after all, or
  /// can't be any more.
  func undone(_ mind: (any LockInMind)?, over lock: any StartingLock, at now: Date)
    -> LockAnswer.Refusal?
  {
    guard !isOver(mind, now) else { return nil }
    let after = mind?.after(command, at: now)
    if case .refused(let no, _) = after?.answer ?? lock.would(command, at: now) { return no }
    if let mind, after?.lock.isJust(mind, at: now) == true { return nil }
    // It would work now, so whatever stood in the way then doesn't. Only iPhone counts its own timers.
    return no == .tooManyLockTimes ? no : .notDone
  }

  /// The evening or the hours it was for have ended. That's the lock's own rule, and "use the usual times"
  /// and taking back a skip are refused as late for nothing else.
  private func isOver(_ mind: (any LockInMind)?, _ now: Date) -> Bool {
    let same: LockCommand
    switch command {
    // Hours may be for a later night than the one that was ahead.
    case .tonight(let span): return span.unlock > at && span.unlock <= now
    case .skipDaytimeToday(let id), .unskipDaytime(let id): same = .unskipDaytime(id)
    case let command where command.isAboutTonight: same = .useUsualTonight
    default: return false
    }
    guard case .refused(.tooLate, _) = mind?.after(same, at: now, asked: at)?.answer else {
      return false
    }
    return true
  }
}

/// Something that was answered and then not done, for a page to say.
struct Undone {
  let why: LockAnswer.Refusal
  /// When a page first said it.
  let seen: Date?
  /// All that it stands for.
  let asks: [Asks.Ask]
  var ids: [Int] { asks.map(\.id) }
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
  /// It says all that the older one did, so only this one need be done. Locking later or turning in with a
  /// friend changes one end of tonight's hours, and the apps chosen for tomorrow aren't those of tonight.
  func replaces(_ older: LockCommand) -> Bool {
    switch (self, older) {
    case (.lockLater, _), (.turnIn, _), (.choose, .refresh), (.refresh, .choose): false
    default: isAboutTheSame(as: older)
    }
  }
  /// Both set the same thing.
  func isAboutTheSame(as other: LockCommand) -> Bool {
    switch (self, other) {
    case (.setUsual, .setUsual), (.setRules, .setRules), (.pause, .pause), (.pause, .resume),
      (.resume, .pause), (.resume, .resume):
      true
    case (.choose(_, let one), .choose(_, let other)),
      (.choose(_, let one), .refresh(_, let other)),
      (.refresh(_, let one), .choose(_, let other)), (.refresh(_, let one), .refresh(_, let other)):
      one == other
    case (.savePlace(let one), .savePlace(let other)): one.id == other.id
    case (.savePlace(let one), .deletePlace(let other)): one.id == other
    case (.deletePlace(let one), .savePlace(let other)): one == other.id
    case (.deletePlace(let one), .deletePlace(let other)): one == other
    default:
      (isAboutTonight && other.isAboutTonight)
        || (daytimeID != nil && daytimeID == other.daytimeID && isAboutToday == other.isAboutToday)
    }
  }
  private var daytimeID: UUID? {
    switch self {
    case .saveDaytime(let lock): lock.id
    case .deleteDaytime(let id), .skipDaytimeToday(let id), .unskipDaytime(let id): id
    default: nil
    }
  }
}
