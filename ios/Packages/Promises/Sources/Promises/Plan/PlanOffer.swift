import Foundation

/// A change the plan would like to make. It's an offer until someone says yes.
public struct PlanOffer: Codable, Sendable, Equatable, Identifiable {
  public let id: UUID
  public let change: PlanChange
  /// After this it's gone, and nothing changes. An offer about tonight ends at the lock.
  public let ends: Date

  public init(id: UUID, change: PlanChange, ends: Date) {
    self.id = id
    self.change = change
    self.ends = ends
  }
}

/// In the order they're offered. Only one lasting change is open at a time, and it stays 7 nights.
public enum PlanChange: Codable, Sendable, Equatable {
  // Tonight only.
  case earlyStart(Span)
  case lateEvent(lock: Date)
  case clocksChange(lock: Date)
  // From now on.
  case goBack(lock: TimeOfDay)
  case lockLater(TimeOfDay)
  /// An earlier lock for someone who takes longer to fall asleep than the lock was set for.
  case lockSooner(TimeOfDay)
  case oneWeekday(weekday: Int, lock: TimeOfDay)
  case weekends(lock: TimeOfDay, unlock: TimeOfDay)
  case earlier(lock: TimeOfDay)
  case steadyMornings(wake: TimeOfDay, weekendWake: TimeOfDay)

  public var isTonightOnly: Bool {
    switch self {
    case .earlyStart, .lateEvent, .clocksChange: true
    default: false
    }
  }
}

/// Why nothing is offered this week. Said plainly, so a quiet week doesn't look like a broken one.
public enum HoldingStill: String, Codable, Sendable {
  case nothingToChange, newChangeSettling, testRunning, trip, situation, notEnoughNights
  case theyChoseByHand, asFarAsItGoes, wentBack
}

public enum PlanCommand: Codable, Sendable, Equatable {
  case answer(PlanOffer.ID, yes: Bool)
  case setLine(PlanLineKind, TimeOfDay, ends: TimeOfDay?)
  case remove(PlanLineKind)
  case add(PlanLineKind)
  /// Takes back the last `setLine`, `remove` or `add`, if nothing else was sent since, and leaves it
  /// out of the history. `.expired` when there's nothing to take back.
  case undo
  /// An answer to a question, by the question's id. It always changes the plan, or it isn't asked.
  case told(question: String, answers: [String])
  case set(Situation, Bool)
  /// They typed their own times.
  case usualTimes(asleep: TimeOfDay, awake: TimeOfDay, weekend: Bool)
  /// Lock and unlock times someone chose, kept exactly as they are. They say nothing about sleep, so
  /// sleep times typed before stay. Sending them again replaces them, and so does `usualTimes`.
  /// An empty set takes them back.
  case lockTimes(UsualHours)
  /// Something it worked out, by the fact's name. It may learn it again.
  case forget(fact: String)
  /// Takes one past night off the ones they were ill on.
  case notIll(Night)
  case forgetEverything
  case startOver
  /// Something big is coming: the date of the day, or of the first and last. At most 6 weeks.
  case comingUp(first: Night, last: Night)
  /// This week's days, each from its first start to its last end. Times only.
  case calendarWeek([DateInterval])
  /// Don't wait for Monday after a full week.
  case dontWait
  case ramadan(Ramadan)
  case shifts(Shifts)
  /// The lock was set up and there's no plan: a new iPhone set up from a backup has the lock's
  /// settings and no answer about health. Ignored by a plan that has been saved before.
  case restored(justTheLock: Bool?)
}
