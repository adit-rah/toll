import Foundation

/// One line of someone's plan: a thing to do and a time for it.
public struct PlanLine: Codable, Sendable, Equatable, Identifiable {
  public let kind: PlanLineKind
  /// Nil for a line that has no time, such as one that starts when someone wakes.
  public let time: TimeOfDay?
  /// Set for free time, which has a start and an end.
  public let ends: TimeOfDay?
  public let reason: PlanReason
  /// Changed by hand. It stays put, and nothing is suggested about it for 4 weeks.
  public let byHand: Bool

  public var id: PlanLineKind { kind }

  public init(
    _ kind: PlanLineKind, at time: TimeOfDay?, ends: TimeOfDay? = nil, reason: PlanReason,
    byHand: Bool = false
  ) {
    self.kind = kind
    self.time = time
    self.ends = ends
    self.reason = reason
    self.byHand = byHand
  }
}

public enum PlanLineKind: String, Codable, Sendable, CaseIterable {
  case alarm, goOutside, lastCoffee, freeTime, dimLights, tomorrowsTasks, reminder, lock, unlock
}

/// Why a line is there and has the time it has. The words for each are in the plan's words file.
public enum PlanReason: Codable, Sendable, Equatable {
  /// This many minutes before they usually fall asleep.
  case beforeSleep(minutes: Int)
  /// For someone who can't stop thinking: before they get into bed.
  case beforeBed(minutes: Int)
  case beforeLock(minutes: Int)
  case afterWaking(minutes: Int)
  case usualWaking
  case theyChose
  /// A line nobody's answers called for. Its time is counted as always.
  case theyAddedIt
  /// From times they typed.
  case timeTheyGave
  /// From when steps stop and start, which isn't when someone falls asleep.
  case fromSteps
  /// It moves with something that happens only this night.
  case tonightOnly
}

/// A line that isn't in the plan, and why. It can always be added back.
public struct LeftOut: Codable, Sendable, Equatable {
  public let kind: PlanLineKind
  public let why: Why

  public init(_ kind: PlanLineKind, _ why: Why) {
    self.kind = kind
    self.why = why
  }

  public enum Why: String, Codable, Sendable {
    case theyRemovedIt, notAsked, answerRuledItOut, situation, shortOfSleep, justTheLock
  }
}

/// Where someone's times come from, so a page can say no more than is known.
public enum TimesFrom: Codable, Sendable, Equatable {
  case sleep(nights: Int)
  case steps(days: Int)
  case typed
}

public struct Plan: Codable, Sendable, Equatable {
  /// In the order of a day, from waking.
  public let lines: [PlanLine]
  public let leftOut: [LeftOut]
  public let from: TimesFrom
  /// Friday and Saturday nights, when they have times of their own.
  public let weekend: [PlanLine]?

  /// True when the weekend times they typed were brought to within an hour of the weekdays', so a
  /// page can say so. Nil or false when they're as typed.
  public let heldWeekend: Bool?

  public init(
    lines: [PlanLine], leftOut: [LeftOut] = [], from: TimesFrom, weekend: [PlanLine]? = nil,
    heldWeekend: Bool? = nil
  ) {
    self.lines = lines
    self.leftOut = leftOut
    self.from = from
    self.weekend = weekend
    self.heldWeekend = heldWeekend
  }

  public func line(_ kind: PlanLineKind) -> PlanLine? { lines.first { $0.kind == kind } }
}
