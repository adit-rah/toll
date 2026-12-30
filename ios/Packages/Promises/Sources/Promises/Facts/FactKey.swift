import Foundation

/// The name of a fact and the type of its value. A new kind of fact is one `static var` in the file of
/// the part that makes it; nothing here changes.
public struct FactKey<Value: Codable & Sendable & Equatable>: Sendable {
  public let id: String
  public init(_ id: String) { self.id = id }
}

/// Everything known now. Values are kept encoded, so a build that doesn't know a fact carries it along
/// untouched instead of losing it.
public struct Facts: Codable, Sendable, Equatable {
  private var held: [String: Data]

  public init() { held = [:] }

  public subscript<V>(_ key: FactKey<V>) -> Fact<V>? {
    get { held[key.id].flatMap { try? Encoded.decoder.decode(Fact<V>.self, from: $0) } }
    set { held[key.id] = newValue.flatMap { try? Encoded.encoder.encode($0) } }
  }

  /// The value, or nil if it isn't known or has ended.
  public func value<V>(_ key: FactKey<V>, at now: Date) -> V? { self[key]?.value(at: now) }

  /// Every fact's name, for the page that lists them and lets someone delete one.
  public var ids: [String] { held.keys.sorted() }
  public mutating func delete(_ id: String) { held[id] = nil }
}

/// The facts more than one part reads. Anything only one part uses is declared in that part.
extension FactKey where Value == TimeOfDay {
  /// When they usually fall asleep, on the nights before a workday.
  public static var asleep: Self { .init("asleep.weeknight") }
  public static var asleepWeekend: Self { .init("asleep.weekend") }
  public static var awake: Self { .init("awake.weekday") }
  public static var awakeWeekend: Self { .init("awake.weekend") }
}

extension FactKey where Value == Bool {
  /// From the health question. The plan gives it; the driving warning reads it.
  public static var fallsAsleepInDay: Self { .init("health.sleepyByDay") }
}

extension FactKey where Value == Int {
  /// Minutes asleep last night. It ends that evening.
  public static var lastNightMinutes: Self { .init("lastNight.minutes") }
}

extension FactKey where Value == Span {
  /// From falling asleep to waking last night. `lock` is asleep, `unlock` is awake.
  public static var lastNight: Self { .init("lastNight.span") }
}

/// When one night's sleep began and ended.
public struct FoundNight: Codable, Sendable, Equatable {
  public let asleep: TimeOfDay
  public let awake: TimeOfDay

  public init(asleep: TimeOfDay, awake: TimeOfDay) {
    self.asleep = asleep
    self.awake = awake
  }
}

extension FactKey where Value == [FoundNight] {
  /// The nights the usual times came from, oldest first. Nil when they were typed or stay hidden.
  public static var foundNights: Self { .init("sleeps.found") }
}

/// When they got up after one night.
public struct WakeUp: Codable, Sendable, Equatable {
  public let night: Night
  public let time: TimeOfDay

  public init(_ night: Night, _ time: TimeOfDay) {
    self.night = night
    self.time = time
  }
}

extension FactKey where Value == [WakeUp] {
  /// The last 14 nights, oldest first, from a sleep tracker and never from steps. Nil for anyone whose
  /// sleep times stay hidden.
  public static var recentWakeUps: Self { .init("wakes.recent") }
}

extension FactKey where Value == HealthAnswer {
  /// Where the health question stands. Not known means nothing it would allow is offered.
  public static var healthAnswer: Self { .init("health.answer") }
}

/// When they fell asleep on one night.
public struct SleepStart: Codable, Sendable, Equatable {
  public let night: Night
  public let time: TimeOfDay

  public init(_ night: Night, _ time: TimeOfDay) {
    self.night = night
    self.time = time
  }
}

extension FactKey where Value == [SleepStart] {
  /// The last 14 nights, oldest first, from a sleep tracker. Nil for anyone whose sleep times stay
  /// hidden.
  public static var recentSleepStarts: Self { .init("sleeps.recent") }
}

extension FactKey where Value == Bool {
  /// Whether a sleep tracker has ever been read. Nil for anyone whose sleep times stay hidden, so
  /// nothing about a watch is said to them.
  public static var sleepTracked: Self { .init("sleeps.tracked") }
}

/// How far the plan has moved the lock earlier, and since how many weeks ago.
public struct LockMoved: Codable, Sendable, Equatable {
  public let minutes: Int
  public let weeks: Int

  public init(minutes: Int, weeks: Int) {
    self.minutes = minutes
    self.weeks = weeks
  }
}

extension FactKey where Value == LockMoved {
  /// Nil when the lock is where it was before any step.
  public static var lockMoved: Self { .init("plan.moved") }
}

extension FactKey where Value == Bool {
  /// Earlier nights, after someone said they lie awake longer or worry more: false while one yes
  /// holds them back, true once a second has stopped them.
  public static var earlierStopped: Self { .init("plan.earlierStopped") }
  /// Whether they've slept 7 hours or more for 4 weeks, as measured. The plan gives it.
  public static var sleptSevenForFourWeeks: Self { .init("sleep.sevenForFourWeeks") }
  public static var wantsMoreSleep: Self { .init("plan.wantsMore") }
  /// Whether this Sunday's review should be said to be ready: not one already looked through, and
  /// for someone who has let 3 go by or asked for it, only the month's first.
  public static var reviewDue: Self { .init("plan.reviewDue") }
  /// Tonight's question about its own times has had its answer, a yes or a no.
  public static var answeredTonight: Self { .init("plan.answeredTonight") }
  /// "Go outside" reads "Open the curtains" for someone who can't get out, wherever it's said.
  public static var opensCurtains: Self { .init("plan.opensCurtains") }
  /// Whether they asked for it once a month.
  public static var reviewsMonthly: Self { .init("plan.reviewsMonthly") }
  /// Whether it's time to ask, once, how their afternoons are after 4 weeks.
  public static var asksAfternoons: Self { .init("plan.asksAfternoons") }
}

extension FactKey where Value == [PlanQuestion] {
  /// What the plan is asking just now. The app puts it in the snapshot.
  public static var planAsks: Self { .init("plan.asks") }
}

extension FactKey where Value == Night {
  /// The last Sunday whose review was looked through.
  public static var lastReview: Self { .init("plan.lastReview") }
}

/// How long they slept over the plan's first 12 weeks, against the 12 before it, in minutes.
public struct TwelveWeeks: Codable, Sendable, Equatable {
  public enum Change: String, Codable, Sendable { case longer, shorter, same }
  public let change: Change
  public let before: Int
  public let after: Int

  public init(_ change: Change, before: Int, after: Int) {
    self.change = change
    self.before = before
    self.after = after
  }

  /// What a page may show of it: less sleep is not said.
  public var sayable: TwelveWeeks? { change == .shorter ? nil : self }
}

extension FactKey where Value == TwelveWeeks {
  /// Only in the 4 weeks after week 12, only from a tracker, and never where sleep times stay
  /// hidden.
  public static var twelveWeeks: Self { .init("plan.twelveWeeks") }
}

extension FactKey where Value == Night {
  /// The last night the clock of the place changed, however long ago.
  public static var lastZoneChange: Self { .init("plan.lastZoneChange") }
}

extension FactKey where Value == [Bool] {
  /// Whether each evening's free time was well spent, as they said, oldest first.
  public static var freeTimeWas: Self { .init("freeTime.was") }
}

/// How long one evening's free time was.
public struct FreeMinutes: Codable, Sendable, Equatable {
  public let night: Night
  public let minutes: Int
  /// What they said of it. Nil when nothing was answered.
  public let well: Bool?

  public init(night: Night, minutes: Int, well: Bool? = nil) {
    self.night = night
    self.minutes = minutes
    self.well = well
  }
}

extension FactKey where Value == [FreeMinutes] {
  /// Evenings that are over, the last three weeks of them.
  public static var freeMinutes: Self { .init("freeTime.minutes") }
}

extension FactKey where Value == [Night] {
  /// Nights they said they were ill.
  public static var illNights: Self { .init("plan.illNights") }
}

/// Turns something outside the app into facts. It keeps no raw steps and no calendar titles.
public protocol Sensing: Sendable {
  func facts(at now: Date) async -> Facts
}

extension FactKey where Value == Int {
  /// How long they usually sleep on weeknights, and how much later they wake at weekends.
  public static var weeknightSleepMinutes: Self { .init("sleep.weeknight.minutes") }
  public static var weekendLaterMinutes: Self { .init("weekend.later") }
}

extension FactKey where Value == Bool {
  /// What they last asked of the lock is neither done nor saved, so closing the app would lose it.
  public static var lockUnsaved: Self { .init("lock.unsaved") }
}

extension FactKey where Value == LockAnswer.Refusal {
  /// Why the lock said no to the last tap. It ends a minute or so later, and is never saved.
  public static var lockRefused: Self { .init("lock.refused") }
  /// The same, when it came after the page they tapped on had turned: whichever is open says it.
  public static var lockRefusedLate: Self { .init("lock.refusedLate") }
}
