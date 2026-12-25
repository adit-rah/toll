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
    return Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(),
      plan: plan.plan(at: now), tonight: plan.tonight(ahead), offer: plan.offer(at: now),
      holdingStill: plan.holdingStill(at: now), situation: person.situation,
      facts: .standIn(person, at: now),
      sky: .toronto, friends: StandInFriends.some(person.friends),
      myLook: .init(window: .rooftops, shape: .panes, frame: .white),
      allowed: allowed)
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
    return facts
  }
}

extension SkyPlace {
  public static let toronto = SkyPlace(
    city: "Toronto", latitude: 43.65, longitude: -79.38, timeZone: "America/Toronto",
    snowyWinters: true)
}
