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

    public init(_ command: LockCommand, at: Date, tries: Int? = nil) {
      (self.command, self.at, self.tries) = (command, at, tries)
    }
  }
  public var all: [One]
  public init(_ all: [One] = []) { self.all = all }

  /// One that can't be read costs that one.
  public init(from decoder: any Decoder) throws {
    struct Maybe: Decodable {
      let one: One?
      init(from decoder: any Decoder) { one = try? One(from: decoder) }
    }
    all = try decoder.container(keyedBy: CodingKeys.self).decode([Maybe].self, forKey: .all)
      .compactMap(\.one)
  }
  private enum CodingKeys: CodingKey { case all }
}

extension LockAsked.One {
  /// Two openings that ended while the lock was at it are enough.
  var isGivenUp: Bool { (tries ?? 0) >= 2 }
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
  /// Both set the same thing, so the later one stands for both.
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
