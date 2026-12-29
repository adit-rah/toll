import Foundation

/// The lock, as everyone else sees it.
public protocol LockPart: Sendable {
  func status(at now: Date) -> LockStatus
  /// The answer says what happened, so a page never guesses.
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer
  /// What `send` would answer now, and the status after it. It changes nothing, so a page can say what a
  /// button does before anyone presses it. iPhone can still refuse when it's really sent.
  func would(_ command: LockCommand, at now: Date) -> LockAnswer
  /// Newest last.
  func nights() -> [NightRecord]
  func usual() -> UsualHours?
  func rules() -> NightRules
  func daytime() -> [DaytimeLock]
  func places() -> [SavedPlace]
  /// All five at once, for a lock that opens its file at every question.
  func notes() -> LockNotes
  /// Reads again what iPhone says, as at every opening of the app.
  func look(at now: Date) async
  /// Whether they're inside each place, as iPhone says.
  func seen(_ places: [UUID: Bool], at now: Date) async
}

extension LockPart {
  public func look(at now: Date) async {}
  public func seen(_ places: [UUID: Bool], at now: Date) async {}
}

public enum LockAnswer: Codable, Sendable, Equatable {
  case done(LockStatus)
  /// Kept, and it starts when apps next unlock.
  case fromMorning(LockStatus)
  case refused(Refusal, LockStatus)

  public var status: LockStatus {
    switch self {
    case .done(let status), .fromMorning(let status), .refused(_, let status): status
    }
  }

  public enum Refusal: String, Codable, Sendable {
    /// More than 6 hours before the lock.
    case tooEarly
    /// The time it was about has passed.
    case tooLate
    case alreadyLocked
    case notLocked
    /// More than `LockCommand.latest` after the usual time. "Skip tonight" is still there.
    case tooMuchLater
    /// The usual lock time passed while Undo was waiting.
    case nothingToUndo
    case noUnlocksLeft
    /// iPhone wouldn't take the timer that locks again, so nothing was unlocked.
    case timerRefused
    /// iPhone allows 20 timers, and the night keeps its own.
    case tooManyLockTimes
    case tooLong
    /// Under 15 minutes, which iPhone can't time.
    case tooShort
    case notSetUp
    /// The files were written by a newer version of the app.
    case readOnly
    /// It was answered and then couldn't be done, and nothing stands in its way now. The lock itself
    /// never says this.
    case notDone
  }
}

/// How one night went. The lock writes it, once, after the night.
public struct NightRecord: Codable, Sendable, Equatable {
  public let night: Night
  public let planned: Span?
  public let start: Start
  public let end: End
  public let unlocks: Int
  public let urgent: Int
  public let version: Int
  /// What locked it, when a tap did.
  public let from: Doorway?
  /// When each unlock began.
  public let unlockedAt: [Date]
  /// When the phone was first used after the lock time, if it lay unused then.
  public let firstUse: Date?
  public let whyNotDue: WhyNotDue?
  /// How many of `unlocks` were asked for from one and the same locked app or site: the one with the
  /// most. Which one it was is written nowhere. Nil when nothing says.
  public let sameOne: Int?

  public init(
    night: Night, planned: Span?, start: Start, end: End, unlocks: Int = 0, urgent: Int = 0,
    version: Int, from: Doorway? = nil, unlockedAt: [Date] = [], firstUse: Date? = nil,
    whyNotDue: WhyNotDue? = nil, sameOne: Int? = nil
  ) {
    self.night = night
    self.planned = planned
    self.start = start
    self.end = end
    // Some were written down with one less than none.
    self.unlocks = max(0, unlocks)
    self.urgent = urgent
    self.version = version
    self.from = from
    self.unlockedAt = unlockedAt
    self.firstUse = firstUse
    self.whyNotDue = whyNotDue
    self.sameOne = sameOne
  }

  public init(from decoder: Decoder) throws {
    let box = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      night: try box.decode(Night.self, forKey: .night),
      planned: try box.decodeIfPresent(Span.self, forKey: .planned),
      start: try box.decode(Start.self, forKey: .start),
      end: try box.decode(End.self, forKey: .end),
      unlocks: try box.decode(Int.self, forKey: .unlocks),
      urgent: try box.decode(Int.self, forKey: .urgent),
      version: try box.decode(Int.self, forKey: .version),
      from: try box.decodeIfPresent(Doorway.self, forKey: .from),
      unlockedAt: try box.decode([Date].self, forKey: .unlockedAt),
      firstUse: try box.decodeIfPresent(Date.self, forKey: .firstUse),
      whyNotDue: try box.decodeIfPresent(WhyNotDue.self, forKey: .whyNotDue),
      sameOne: try box.decodeIfPresent(Int.self, forKey: .sameOne))
  }

  public enum Start: Codable, Sendable, Equatable {
    case onTime
    case early(minutes: Int)
    /// The phone lay unused at the lock time. A good night, not a late one.
    case firstUse
    /// In use, and apps stayed unlocked for more than 2 minutes after the lock time.
    case late(minutes: Int)
    case cantTell
    /// Skipped, paused, away, or not set up. Nothing was due.
    case notDue
    /// It was due and never came.
    case never
  }

  public enum WhyNotDue: String, Codable, Sendable {
    case skipped, paused, ill, away, notAtHome, noLockThatDay, notSetUp
  }

  public enum End: Codable, Sendable, Equatable {
    case onTime
    case late(minutes: Int)
    case imUp
    case cantTell
    case notDue
  }

  /// A night with a lock counts, however it went after that.
  public var locked: Bool {
    switch start {
    case .onTime, .early, .firstUse, .late: true
    case .cantTell, .notDue, .never: false
    }
  }

  /// The lock started on time and ran to the end with at most one unlock of either kind.
  public var held: Bool {
    switch start {
    case .onTime, .early, .firstUse: unlocks + urgent <= 1
    default: false
    }
  }
}
