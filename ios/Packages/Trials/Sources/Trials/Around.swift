import Foundation
import Promises

/// What a test needs to know about someone at one moment. What isn't known is nil, and nil never
/// allows anything.
public struct Around: Sendable {
  public var now: Date
  public var calendar: Calendar
  public var usual: UsualHours?
  public var health: HealthAnswer?
  public var situation: Situation
  public var paused: Bool
  /// From a sleep tracker. Nil when there's none, or when sleep times stay hidden.
  public var sleeps: [SleepStart]?

  public init(
    now: Date, calendar: Calendar, usual: UsualHours? = nil, health: HealthAnswer? = nil,
    situation: Situation = [], paused: Bool = false,
    sleeps: [SleepStart]? = nil
  ) {
    self.now = now
    self.calendar = calendar
    self.usual = usual
    self.health = health
    self.situation = situation
    self.paused = paused
    self.sleeps = sleeps
  }

  /// Nobody is offered a test in one of these, and one that's on ends.
  static let noTests: Situation = [
    .justTheLock, .troubleSleeping, .healthCaution, .newBaby, .hardTime, .ill, .away, .shifts,
    .ramadan, .somethingBig,
  ]

  private var livesUsually: Bool { !paused && situation.isDisjoint(with: Self.noTests) }

  /// Only a clear answer to the health question, and only with nights to compare.
  public var mayTest: Bool {
    health?.mayOfferEarlierNapOrTest == true && livesUsually && !(sleeps ?? []).isEmpty
  }

  /// Whether the tests have a place in their life now, whatever they answered about their health: the
  /// page itself says when that turns them off.
  public var hasPlaceForTests: Bool {
    !paused && situation.isDisjoint(with: Self.noTests.subtracting(.healthCaution))
  }

  /// Nothing can be compared, because no night is known.
  public var seesNoNights: Bool { hasPlaceForTests && (sleeps ?? []).isEmpty }

  /// An answer that can't be read just now ends nothing: only one that says so does.
  var endsTests: Bool { health == .careful || !livesUsually }

  /// The day they're in: until the apps unlock it's still yesterday, at 3:00 am too.
  public var today: Night {
    if let hours = everyDay {
      return Snapshot.tonightsNight(at: now, usual: hours, calendar: calendar)
    }
    let night = Night(containing: now, in: calendar)
    guard let starts = night.date(at: Numbers.newDayFrom, in: calendar), now >= starts else {
      return night
    }
    return night.adding(1, in: calendar)
  }

  /// When apps lock tonight.
  public var lock: TimeOfDay? { everyDay?.byWeekday[today.weekday(in: calendar)]?.lock }

  /// A night with no lock of its own still has a day before it, so it borrows another's hours.
  private var everyDay: UsualHours? {
    guard let usual, let any = usual.byWeekday.min(by: { $0.key < $1.key })?.value else {
      return nil
    }
    return UsualHours(
      byWeekday: Dictionary(
        uniqueKeysWithValues: (1...7).map { ($0, usual.byWeekday[$0] ?? any) }))
  }

  /// A test starts with a whole day, so one begun after today's coffee can't spoil its first.
  var firstDay: Night { today.adding(1, in: calendar) }
}

extension Around {
  public init(_ now: Snapshot) {
    let paused = if case .paused = now.lock.state { true } else { false }
    self.init(
      now: now.now, calendar: now.calendar, usual: now.usual,
      health: now.facts.value(.healthAnswer, at: now.now), situation: now.situation,
      paused: paused, sleeps: now.facts.value(.recentSleepStarts, at: now.now))
  }
}

extension OwnKey where Value == Trials {
  static var trials: Self { .init("trials") }
}

extension OwnState {
  /// Nil until whoever keeps them has read them.
  public var trials: Trials? {
    get { self[.trials] }
    set { self[.trials] = newValue }
  }
}
