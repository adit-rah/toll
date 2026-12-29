import Foundation

/// The one part that works out a time, and can say why. It never moves the lock: it asks, and shows
/// the lock's answer.
public protocol PlanPart: Sendable {
  func plan(at now: Date) -> Plan?
  /// False while there's a plan's file and it can't be read. Asking tries it again.
  func canRead() -> Bool
  /// The plan with this night's changes in it.
  func tonight(_ night: Night) -> Tonight?
  func offer(at now: Date) -> PlanOffer?
  func holdingStill(at now: Date) -> HoldingStill?
  /// What they chose about "Just the lock", and nothing that's only taken to be careful. Nil while
  /// that isn't known.
  func justTheLockChoice() -> Bool?
  func situation(at now: Date) -> Situation
  /// What changed, when, and what they said. Newest first.
  func history() -> [PlanEvent]
  func send(_ command: PlanCommand, at now: Date) async -> PlanAnswer
  /// The questions whose answers would change the plan now, the one that matters most first.
  func questions(at now: Date) -> [PlanQuestion]
  /// What the plan has worked out, for other parts to read.
  func facts(at now: Date) -> Facts
  /// Where the health question stands.
  func healthAnswer() -> HealthAnswer
  func words(for offer: PlanOffer, name: String, at now: Date) -> OfferWords
  /// "Go outside" reads "Open the curtains" for someone who can't get outside.
  func opensCurtains() -> Bool
  /// Every night the phone has, as it reads them now.
  func read(nights: [SleepDay], at now: Date)
  /// The nights the plan holds now, to read only. None when it can't be read.
  func nightsRead() -> [SleepDay]
  /// The end of tonight's last event and the start of tomorrow's first. Times only.
  func calendarTimes(lastEnd: Date?, firstStart: Date?, at now: Date)
  /// Sends the lock anything agreed that is due tonight. Call it when the app runs.
  func settle(at now: Date) async
  /// The lock said yes to this at once, and then couldn't do it. The plan takes back what it made of that
  /// command, which was sent `at`, and of nothing else.
  func lockRefused(_ command: LockCommand, asked at: Date, at now: Date)
}

/// This evening and tomorrow morning, as real moments, in order.
public struct Tonight: Codable, Sendable, Equatable {
  public let night: Night
  public let lines: [Moment]
  /// Why this night isn't like the others. Nil on a usual night.
  public let change: PlanChange?

  public init(night: Night, lines: [Moment], change: PlanChange? = nil) {
    self.night = night
    self.lines = lines
    self.change = change
  }

  public struct Moment: Codable, Sendable, Equatable {
    public let line: PlanLine
    public let at: Date
    public let ends: Date?

    public init(_ line: PlanLine, at: Date, ends: Date? = nil) {
      self.line = line
      self.at = at
      self.ends = ends
    }
  }

  public func next(after now: Date) -> Moment? { lines.first { $0.at > now } }
}

public struct PlanEvent: Codable, Sendable, Equatable {
  public let at: Date
  public let what: What
  /// The time it was and the time it became, where there's one to say: the lock's, a line's, or the
  /// wake-up for steady mornings. A "keep" has the same in both. All three are nil in what was
  /// kept before they were.
  public let before: TimeOfDay?
  public let after: TimeOfDay?
  public let why: Why?

  public init(
    at: Date, what: What, before: TimeOfDay? = nil, after: TimeOfDay? = nil, why: Why? = nil
  ) {
    self.at = at
    self.what = what
    self.before = before
    self.after = after
    self.why = why
  }

  public enum Why: Codable, Sendable, Equatable {
    case saidYes, saidKeep
    /// Said yes to a later lock on the nights they sleep later.
    case sleepsLater
    /// Their answer to a question added the line or took it out.
    case answered(PlanQuestion)
    /// They changed it themselves.
    case theyChose
  }

  public enum What: Codable, Sendable, Equatable {
    case started(lock: TimeOfDay)
    case changed(PlanChange)
    case kept(PlanChange)
    case byHand(PlanLineKind, TimeOfDay)
    case added(PlanLineKind)
    case removed(PlanLineKind)
    case situation(Situation, Bool)
  }
}

public enum PlanAnswer: Codable, Sendable, Equatable {
  case done
  /// The lock couldn't take it, so the plan didn't change either.
  case notApplied(LockAnswer.Refusal)
  /// The time it would have now is after the lock.
  case needsANewTime(PlanLineKind)
  case expired
}

extension PlanPart {
  public func nightsRead() -> [SleepDay] { [] }
  public func lockRefused(_ command: LockCommand, asked at: Date, at now: Date) {}

  public func justTheLockChoice() -> Bool? { nil }
}
