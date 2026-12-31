import Foundation
import Promises

extension Snapshot {
  /// This person, at a time on one evening's night, with every part standing in. December 23, 2026 is
  /// the night in the pictures.
  public static func standIn(
    _ person: Person = People.losesTrack, at time: TimeOfDay = .init(18, 20),
    night: Night = Night(year: 2026, month: 12, day: 23), state: LockState? = nil,
    offer: PlanOffer? = nil, allowed: [SystemQuestion: Bool] = [:]
  ) -> Snapshot {
    let calendar = person.calendar
    let now = night.date(at: time, in: calendar) ?? .distantPast
    let lock = StandInLock(person)
    lock.pretend(state)
    let plan = StandInPlan(person, offer: offer)
    let ahead = Snapshot.tonightsNight(at: now, usual: lock.usual(), calendar: calendar)
    let day = StandInDaytime.of(person)
    let places = lock.places().map {
      PlaceNow(id: $0.id, name: $0.name, allowed: day?.allowed ?? true)
    }
    var snapshot = Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(),
      daytime: lock.daytime(),
      plan: plan.plan(at: now), tonight: plan.tonight(ahead), offer: plan.offer(at: now),
      holdingStill: plan.holdingStill(at: now), situation: person.situation,
      facts: .standIn(person, at: now),
      sky: .toronto, friends: StandInFriends.some(person.friends),
      myLook: .init(window: .rooftops, shape: .panes, frame: .white),
      allowed: allowed,
      friendsNow: StandInFriendsPart(StandInFriends.some(person.friends)).now(at: now),
      places: places, would: { lock.would($0, at: now) })
    if let free = snapshot.tonight?.lines.first(where: { $0.line.kind == .freeTime }),
      let end = free.ends, free.at < end
    {
      snapshot.freeTime = DateInterval(start: free.at, end: end)
      snapshot.lastFreeTime = end <= now ? snapshot.freeTime : nil
    }
    return snapshot
  }
}

extension Facts {
  public static func standIn(_ person: Person, at now: Date) -> Facts {
    var facts = Facts()
    let source: Source = person.from == .typed ? .told : .measured(nights: 28)
    facts[.asleep] = Fact(person.asleep, within: person.spread, source: source, asOf: now)
    facts[.awake] = Fact(person.awake, within: person.spread, source: source, asOf: now)
    if person.sleepyByDay {
      facts[.fallsAsleepInDay] = Fact(true, source: .told, asOf: now)
    }
    if person.from != .typed { facts.addNights(person, at: now, source: source) }
    let plan = StandInPlan(person)
    facts[.healthAnswer] = Fact(plan.healthAnswer(), source: .told, asOf: now)
    if person.weekendLater > 0 { facts.addMornings(person, at: now, source: source) }
    return facts
  }

  /// Four weeks of sleep around their usual times.
  private mutating func addNights(_ person: Person, at now: Date, source: Source) {
    let sway = [-40, 10, -25, -37, 35, 50, -33, -27, -12, 14, 0, 28, 22, -36]
    let nights = (0..<28).map { index in
      FoundNight(
        asleep: person.asleep.adding(sway[index % sway.count]),
        awake: person.awake.adding(sway[(index + 5) % sway.count] / 3))
    }
    self[.foundNights] = Fact(nights, source: source, asOf: now)
  }

  /// Two weeks of getting up, later on weekends.
  private mutating func addMornings(_ person: Person, at now: Date, source: Source) {
    let calendar = person.calendar
    self[.awakeWeekend] = Fact(
      person.awake.adding(person.weekendLater), within: person.spread, source: source, asOf: now)
    let last = Night(containing: now, in: calendar)
    let sway = [2, -4, 6, 0, -5, 7, 14, 3, -2, 1, 8, -3, 0, 16]
    let mornings = sway.enumerated().map { index, minutes in
      let night = last.adding(index - sway.count, in: calendar)
      let later = night.isWeekend(in: calendar) ? person.weekendLater : 0
      return WakeUp(night, person.awake.adding(later + minutes))
    }
    self[.recentWakeUps] = Fact(mornings, source: source, asOf: now)
  }
}

extension SkyPlace {
  public static let toronto = SkyPlace(
    city: "Toronto", latitude: 43.65, longitude: -79.38, timeZone: "America/Toronto",
    snowyWinters: true)
  /// The same place with no snow on its roofs, so pictures of a December evening can be compared.
  public static let torontoWithoutSnow = SkyPlace(
    city: "Toronto", latitude: 43.65, longitude: -79.38, timeZone: "America/Toronto",
    snowyWinters: false)
}
