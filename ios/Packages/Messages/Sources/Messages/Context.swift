import Alarm
import Foundation
import Promises

/// What a friend's note asks a notification for.
public enum FriendEvent: Sendable, Equatable {
  /// `mayLock` is the friend's page's own answer to whether "Lock apps now" may be offered.
  case goToBed(Friend, mayLock: Bool)
  /// `mayAccept` is the friend's page's own answer to whether "Yes" may be offered.
  case turnIn(Friend, at: TimeOfDay, mayAccept: Bool)
  case gave(Friend, window: String)

  var friend: Friend {
    switch self {
    case .goToBed(let friend, _), .turnIn(let friend, _, _), .gave(let friend, _): friend
    }
  }
}

/// Everything a recipe reads. `day` is the calendar date being planned for, which is today except
/// when a notification is planned ahead.
public struct Context: Sendable {
  public var snapshot: Snapshot
  public var history: History
  public var day: Night
  public var event: FriendEvent?
  /// Where the health question stands, as the plan says.
  var health: HealthAnswer
  /// The plan had the answer, or may have, and lost it.
  var lostHealth = false
  let words: Words

  init(
    _ snapshot: Snapshot, _ history: History, _ words: Words, health: HealthAnswer,
    event: FriendEvent? = nil
  ) {
    self.health = health
    self.snapshot = snapshot
    self.history = history
    self.words = words
    self.event = event
    day = Self.date(of: snapshot.now, snapshot.calendar)
  }

  var now: Date { snapshot.now }
  var calendar: Calendar { snapshot.calendar }
  var friend: Friend? { event?.friend }

  /// The window beside a friend's note. Never lit, so it says nothing about who is up.
  var friendWindow: FriendWindow? {
    friend.map {
      // The hour by their own clock, if they share it.
      var theirs = calendar
      theirs.timeZone = $0.timeZone.flatMap(TimeZone.init(identifier:)) ?? calendar.timeZone
      let hour: FriendWindow.Hour =
        switch theirs.component(.hour, from: now) {
        case 6..<10: .morning
        case 10..<17: .day
        case 17..<22: .evening
        default: .night
        }
      return FriendWindow(look: $0.look, hour: hour, lightIsOn: false)
    }
  }

  // MARK: Time

  static func date(of moment: Date, _ calendar: Calendar) -> Night {
    let parts = calendar.dateComponents([.year, .month, .day], from: moment)
    return Night(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
  }

  /// A clock time on a calendar date, unlike `Night.date(at:)`, which puts mornings on the next.
  func on(_ day: Night, _ hour: Int, _ minute: Int = 0) -> Date? {
    calendar.date(
      from: DateComponents(
        year: day.year, month: day.month, day: day.day, hour: hour, minute: minute))
  }

  func time(_ date: Date) -> TimeOfDay {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
  }

  func clock(_ date: Date) -> String { Words.time(time(date)) }

  var hour: Int { time(now).hour }
  var weekday: Int { Night(year: day.year, month: day.month, day: day.day).weekday(in: calendar) }

  /// From now, or from `start`, until `end`. Nil if that's empty.
  func span(_ start: Date?, _ end: Date?) -> DateInterval? {
    guard let start, let end, start < end else { return nil }
    return DateInterval(start: start, end: end)
  }

  /// The interval, if it holds this moment.
  func during(_ start: Date?, _ end: Date?) -> DateInterval? {
    span(start, end).flatMap { $0.start <= now && now < $0.end ? $0 : nil }
  }

  var forNow: DateInterval { DateInterval(start: now, duration: 60 * 60) }

  // MARK: The lock

  var lock: LockStatus { snapshot.lock }

  /// A pause chosen during a lock starts when apps unlock. Nil when none is waiting.
  private var pauseToCome: Date?? {
    if case .pause(_, let until) = lock.waiting { .some(until) } else { nil }
  }

  /// The lock of one night, as it stands. Nil when nothing will lock that night.
  func lockSpan(of night: Night) -> Span? {
    switch lock.state {
    case .notSetUp, .broken: return nil
    case .paused(_, let until):
      guard let until, let resumes = night.date(at: .init(12), in: calendar), resumes >= until
      else { return nil }
    case .skipped, .away:
      if night == snapshot.night { return nil }
    default: break
    }
    if let span = lock.span, Night(containing: span.lock, in: calendar) == night { return span }
    if let until = pauseToCome {
      guard let until, let resumes = night.date(at: .init(12), in: calendar), resumes >= until
      else { return nil }
    }
    return usualSpan(of: night)
  }

  func usualSpan(of night: Night) -> Span? {
    guard let hours = snapshot.usual?.byWeekday[night.weekday(in: calendar)] else { return nil }
    return night.span(lock: hours.lock, unlock: hours.unlock, in: calendar)
  }

  /// The night hours of a moment, whether or not anything locked: between a lock time and its
  /// unlock time. Nothing new is said then, and nothing makes a sound.
  func isNight(_ date: Date) -> Bool {
    let night = Night(containing: date, in: calendar)
    let spans = [lock.span, usualSpan(of: night), usualSpan(of: night.adding(-1, in: calendar))]
    if spans.contains(where: { $0?.contains(date) == true }) { return true }
    if spans.allSatisfy({ $0 == nil }) {
      let hour = time(date).hour
      return hour >= Numbers.nightFromHour || hour < Numbers.nightUntilHour
    }
    return false
  }

  var isNight: Bool { lock.isNight || isNight(now) }

  /// The first moment from `date` that isn't in the night.
  func byDay(_ date: Date?) -> Date? {
    guard let date else { return nil }
    guard isNight(date) else { return date }
    let night = Night(containing: date, in: calendar)
    let spans = [lock.span, usualSpan(of: night), usualSpan(of: night.adding(-1, in: calendar))]
    return spans.compactMap { $0 }.first { $0.contains(date) }?.unlock
  }

  // MARK: What's known

  func moment(_ kind: PlanLineKind) -> Tonight.Moment? {
    switch kind {
    // These belong to the morning just had until the evening is over.
    case .alarm, .goOutside, .unlock: snapshot.morning(kind)
    default: snapshot.tonight?.lines.first { $0.line.kind == kind }
    }
  }

  func fact<V>(_ key: FactKey<V>) -> V? { snapshot.facts.value(key, at: now) }

  /// A sleep time steady enough to speak of, or to time something by: one they set themselves, or a
  /// measured one that hardly moves. Not knowing how much it moves counts as moving. Every sleep time
  /// read here comes through this.
  func steady(_ key: FactKey<TimeOfDay>) -> TimeOfDay? {
    guard let fact = snapshot.facts[key], let value = fact.value(at: now) else { return nil }
    switch fact.source {
    case .told: return value
    case .measured:
      guard let within = fact.within, within <= Numbers.steadyWithinMinutes else { return nil }
      return value
    case .startingGuess: return nil
    }
  }

  /// When they usually fall asleep, once enough nights have gone into it to speak unasked.
  var settledAsleep: TimeOfDay? {
    if case .measured(let nights) = snapshot.facts[.asleep]?.source, nights < Numbers.settledNights
    {
      return nil
    }
    return steady(.asleep)
  }

  var situation: Situation {
    var situation = snapshot.situation
    if let slept = fact(.lastNightMinutes), slept < Numbers.shortNightMinutes {
      situation.insert(.veryShortNight)
    }
    return situation
  }

  /// What would stop an earlier lock being offered isn't there.
  /// A night they said was bad. The pages keep it under this name.
  private struct CalledBad: Codable, Sendable, Equatable { var night: Night }

  var asking: AskingOrder.Today {
    let since = history.started.map { started in
      (0..<Numbers.nightsBeforeNewQuestion).count { started.adding($0, in: calendar) < day }
    }
    return .init(
      day: day, calendar: calendar, isNight: isNight, situation: situation,
      nightsLocked: since ?? snapshot.nights.count,
      badNight: snapshot.own[OwnKey<CalledBad>("bad-night")]?.night)
  }

  var mayOfferEarlierLock: Bool {
    health.mayOfferEarlierNapOrTest && !situation.contains(.healthCaution)
      && !situation.contains(.troubleSleeping)
  }

  /// The lock that's on, or the next one.
  var span: Span? { lock.span ?? lockSpan(of: snapshot.night) }

  /// When iPhone will ring on the morning after a night. The plan's time is only what was wanted.
  func alarm(after night: Night) -> Date? {
    for morning in snapshot.alarmMornings ?? [] where morning.night == night {
      if case .rings(let at) = morning.answer { return at }
    }
    return nil
  }

  /// This morning's wake-up: the alarm if there is one, else when apps unlock.
  var wake: Date? {
    moment(.alarm)?.at ?? moment(.unlock)?.at ?? usualSpan(of: snapshot.night)?.unlock
  }

  /// The last wake-up that has happened, whatever the hour they sleep.
  var lastWake: Date? {
    let night = snapshot.night
    let wakes = [
      moment(.alarm)?.at, usualSpan(of: night.adding(-1, in: calendar))?.unlock,
      usualSpan(of: night)?.unlock,
    ]
    return wakes.compactMap { $0 }.filter { $0 <= now }.max()
  }

  /// The hours after waking: until noon, and never less than a few hours for a late riser.
  var afterWaking: DateInterval? {
    guard let wake = lastWake ?? on(day, Numbers.warningWithoutTimesHour) else { return nil }
    let noon = on(Self.date(of: wake, calendar), 12) ?? wake
    let few = wake.addingTimeInterval(Double(Numbers.warningHours) * 3600)
    return during(wake, max(noon, few))
  }

  func meets(_ need: Recipe.Need) -> Bool {
    switch need {
    case .appsUnlocked: !lock.isLocked
    case .lockWillRun: lockSpan(of: snapshot.night) != nil
    case .planLine(let kind): moment(kind) != nil
    case .fact(let holds): holds(snapshot.facts, now)
    case .allowed(let question): snapshot.allowed[question] == true
    }
  }
}
