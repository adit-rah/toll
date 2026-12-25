import Foundation
import Promises

/// What a test needs to know about someone at one moment. What isn't known is nil, and nil never
/// allows anything.
public struct Around: Sendable {
  public var now: Date
  public var calendar: Calendar
  public var lock: TimeOfDay?
  public var unlock: TimeOfDay?
  public var health: HealthAnswer?
  public var situation: Situation
  public var paused: Bool
  /// From a sleep tracker. Nil when there's none, or when sleep times stay hidden.
  public var sleeps: [SleepStart]?

  public init(
    now: Date, calendar: Calendar, lock: TimeOfDay? = nil, unlock: TimeOfDay? = nil,
    health: HealthAnswer? = nil, situation: Situation = [], paused: Bool = false,
    sleeps: [SleepStart]? = nil
  ) {
    self.now = now
    self.calendar = calendar
    self.lock = lock
    self.unlock = unlock
    self.health = health
    self.situation = situation
    self.paused = paused
    self.sleeps = sleeps
  }

  /// Nobody is offered a test in one of these, and one that's on ends.
  static let noTests: Situation = [
    .justTheLock, .troubleSleeping, .healthCaution, .newBaby, .hardTime, .ill, .away, .shifts,
    .ramadan,
  ]

  private var livesUsually: Bool { !paused && situation.isDisjoint(with: Self.noTests) }

  /// Only a clear answer to the health question, and only with nights to compare.
  public var mayTest: Bool {
    health?.mayOfferEarlierNapOrTest == true && livesUsually && !(sleeps ?? []).isEmpty
  }

  /// An answer that can't be read just now ends nothing: only one that says so does.
  var endsTests: Bool { health == .careful || !livesUsually }

  /// The day they're in: until the apps open it's still yesterday, at 3:00 am too.
  public var today: Night {
    let night = Night(containing: now, in: calendar)
    if let lock, let unlock {
      // Someone who sleeps by day can still be in the night before after noon.
      let before = night.adding(-1, in: calendar)
      if before.span(lock: lock, unlock: unlock, in: calendar)?.contains(now) == true {
        return before
      }
    }
    let opens: Date? =
      if let lock, let unlock {
        night.span(lock: lock, unlock: unlock, in: calendar)?.unlock
      } else {
        night.date(at: Numbers.dayStarts, in: calendar)
      }
    guard let opens, now >= opens else { return night }
    return night.adding(1, in: calendar)
  }

  /// A test starts with a whole day, so one begun after today's coffee can't spoil its first.
  var firstDay: Night { today.adding(1, in: calendar) }
}
