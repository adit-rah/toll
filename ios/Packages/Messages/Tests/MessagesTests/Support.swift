import Foundation
import Promises
import StandIns

@testable import Messages

let name = "Appname"

/// A plan with every line, so every message that needs one can be tried.
func everyLine(lock: TimeOfDay, wake: TimeOfDay) -> [PlanLine] {
  func line(_ kind: PlanLineKind, _ at: TimeOfDay, ends: TimeOfDay? = nil) -> PlanLine {
    PlanLine(kind, at: at, ends: ends, reason: .theyChose)
  }
  return [
    line(.alarm, wake), line(.goOutside, wake.adding(30)), line(.lastCoffee, lock.adding(-500)),
    line(.freeTime, lock.adding(-100), ends: lock.adding(-40)), line(.dimLights, lock.adding(-30)),
    line(.tomorrowsTasks, lock.adding(-20)), line(.reminder, lock.adding(-10)), line(.lock, lock),
    line(.unlock, wake),
  ]
}

func tonight(_ lines: [PlanLine], _ night: Night, _ calendar: Calendar) -> Tonight {
  let moments = lines.compactMap { line -> Tonight.Moment? in
    guard let time = line.time, let at = night.date(at: time, in: calendar) else { return nil }
    return .init(line, at: at, ends: line.ends.flatMap { night.date(at: $0, in: calendar) })
  }
  return Tonight(night: night, lines: moments.sorted { $0.at < $1.at })
}

func span(_ hours: UsualHours, _ night: Night, _ calendar: Calendar) -> Span? {
  guard let h = hours.byWeekday[night.weekday(in: calendar)] else { return nil }
  return night.span(lock: h.lock, unlock: h.unlock, in: calendar)
}

/// Someone's phone at one moment, with everything known about them.
func phone(
  _ person: Person, at now: Date, state: LockState? = nil, lock: TimeOfDay = .init(23, 10),
  wake: TimeOfDay = .init(7), slept: Int? = 433, offer: PlanChange? = nil,
  situation: Situation = []
) -> Snapshot {
  let calendar = person.calendar
  let hours = UsualHours(every: .init(lock: lock, unlock: wake))
  let lines = everyLine(lock: lock, wake: wake)
  let current = Night(containing: now, in: calendar)
  let on = [current.adding(-1, in: calendar), current].compactMap { span(hours, $0, calendar) }
    .first { $0.contains(now) }
  let next =
    on
    ?? span(hours, current, calendar).flatMap { $0.lock > now && state != .skipped ? $0 : nil }
    ?? span(hours, current.adding(1, in: calendar), calendar)
  let real: LockState = state ?? (on != nil ? .locked(.init(since: on?.lock ?? now)) : .open)
  var facts = Facts()
  func fact<V>(_ key: FactKey<V>, _ value: V) {
    // Someone steady: a quarter of an hour either way.
    facts[key] = Fact(value, within: 15, source: .measured(nights: 28), asOf: now)
  }
  fact(.asleep, lock.adding(60))
  fact(.awake, wake)
  fact(.drinksCoffeeLate, true)
  fact(.naps, true)
  fact(.leavesHome, TimeOfDay(8, 20))
  fact(.firstStartTomorrow, wake.adding(30))
  fact(.nightsRanLater, 5)
  fact(.weekendLaterMinutes, 120)
  fact(.weeknightSleepMinutes, 440)
  fact(.nightsKnown, 28)
  if let slept { fact(.lastNightMinutes, slept) }
  // And their alarm is set, so iPhone holds it for each morning ahead.
  let rings = (-1...7).compactMap {
    current.adding($0, in: calendar).date(at: wake, in: calendar)
  }
  facts[.alarmsHeld] = Fact(AlarmsHeld(rings: rings), source: .told, asOf: now)
  let nights = (1...14).reversed().map {
    NightRecord(
      night: current.adding(-$0, in: calendar), planned: nil, start: .onTime, end: .onTime,
      unlocks: $0 % 3 == 0 ? 1 : 0, version: 1)
  }
  var snapshot = Snapshot(
    now: now, calendar: calendar,
    lock: LockStatus(real, span: next, apps: 6, unlocksLeft: 3, version: 1), usual: hours,
    nights: nights, plan: Plan(lines: lines, from: .sleep(nights: 28)),
    tonight: tonight(lines, current, calendar),
    offer: offer.map {
      PlanOffer(id: UUID(), change: $0, ends: now.addingTimeInterval(86_400))
    },
    situation: situation, facts: facts, sky: .toronto,
    friends: StandInFriends.some(2), allowed: [.alarms: true, .notifications: true])
  // As the part that keeps free time fills it: what the plan says, when nobody has changed it.
  if let free = snapshot.tonight?.lines.first(where: { $0.line.kind == .freeTime }),
    let end = free.ends, free.at < end
  {
    snapshot.freeTime = DateInterval(start: free.at, end: end)
    snapshot.lastFreeTime = end <= now ? snapshot.freeTime : nil
  }
  return snapshot
}

/// The same, at a clock time on the night of December 23, for someone who locks at 11:10 pm.
func rich(
  _ time: TimeOfDay, _ night: Night = Night(year: 2026, month: 12, day: 23),
  person: Person = People.losesTrack, state: LockState? = nil, lock: TimeOfDay = .init(23, 10),
  wake: TimeOfDay = .init(7), slept: Int? = 433, offer: PlanChange? = nil,
  situation: Situation = []
) -> Snapshot {
  let now = night.date(at: time, in: person.calendar) ?? .distantPast
  return phone(
    person, at: now, state: state, lock: lock, wake: wake, slept: slept, offer: offer,
    situation: situation)
}

func messenger(
  _ history: History = .init(), calendar: Calendar = People.losesTrack.calendar,
  health: HealthAnswer = .clear
) -> Messenger {
  Messenger(appName: name, health: { health }, history: history, calendar: { calendar })
}

/// iPhone's list, in memory.
actor FakeCentre: NotificationCentre {
  var waiting: [String: Planned] = [:]
  var others: Set<String> = ["someone-else.1"]
  var allowed = true

  func isAllowed() -> Bool { allowed }
  func allow(_ yes: Bool) { allowed = yes }
  var shown: Set<String> = []
  func delivered() -> [String] { shown.sorted() }
  func removeDelivered(_ identifiers: [String]) { shown.subtract(identifiers) }
  func add(_ planned: Planned) -> Bool {
    waiting[planned.identifier] = planned
    return true
  }
  func pending() -> [String] { waiting.keys.sorted() + others.sorted() }
  func remove(_ identifiers: [String]) {
    for id in identifiers {
      waiting[id] = nil
      others.remove(id)
    }
  }
  /// What has come due, taken off the list.
  func deliver(until now: Date) -> [Planned] {
    let due = waiting.values.filter { $0.at <= now }.sorted { $0.at < $1.at }
    for each in due {
      waiting[each.identifier] = nil
      shown.insert(each.identifier)
    }
    return due
  }
}

extension FakeCentre {
  func waitingNow() -> [Planned] { Array(waiting.values) }
}

extension FakeCentre {
  func forbid() { allowed = false }
}
