import Foundation
import Promises

/// A plan that never changes: the lock, and the lines this person would get, by the simple rules.
public struct StandInPlan: PlanPart {
  public let person: Person
  public var waiting: PlanOffer?

  public init(_ person: Person, offer: PlanOffer? = nil) {
    self.person = person
    waiting = offer
  }

  public func canRead() -> Bool { true }

  public func plan(at now: Date) -> Plan? {
    let lock = person.asleep.adding(-30).rounded(to: 10)
    var lines = [PlanLine(.lock, at: lock, reason: .beforeSleep(minutes: 30))]
    if !person.situation.contains(.justTheLock) {
      lines.append(
        .init(.goOutside, at: person.awake.adding(30), reason: .afterWaking(minutes: 30)))
      lines.append(.init(.dimLights, at: lock.adding(-30), reason: .beforeLock(minutes: 30)))
      if person.drinksCoffeeLate {
        lines.append(.init(.lastCoffee, at: lock.adding(-500), reason: .beforeLock(minutes: 500)))
      }
      if person.keepsUp.contains(.onlyFreeTime) {
        let from = lock.adding(-100)
        lines.append(
          .init(.freeTime, at: from, ends: from.adding(60), reason: .beforeLock(minutes: 40)))
      }
      if person.keepsUp.contains(.cantStopThinking) {
        lines.append(.init(.tomorrowsTasks, at: lock.adding(-20), reason: .beforeLock(minutes: 20)))
      }
      if person.keepsUp.contains(.losesTrack) {
        lines.append(.init(.reminder, at: lock.adding(-10), reason: .beforeLock(minutes: 10)))
      }
    }
    lines.append(.init(.unlock, at: person.awake, reason: .usualWaking))
    // From waking: the morning first, then the evening, past midnight last.
    let wake = person.awake.minutes
    let sorted = lines.sorted {
      (($0.time?.minutes ?? 0) - wake + 1440) % 1440 < (($1.time?.minutes ?? 0) - wake + 1440)
        % 1440
    }
    return Plan(lines: sorted, from: person.from)
  }

  public func tonight(_ night: Night) -> Tonight? {
    let calendar = person.calendar
    let moments = (plan(at: .distantPast)?.lines ?? []).compactMap { line -> Tonight.Moment? in
      guard let time = line.time, let at = night.date(at: time, in: calendar) else { return nil }
      return .init(line, at: at, ends: line.ends.flatMap { night.date(at: $0, in: calendar) })
    }
    return Tonight(night: night, lines: moments.sorted { $0.at < $1.at })
  }

  public func offer(at now: Date) -> PlanOffer? { waiting.flatMap { $0.ends > now ? $0 : nil } }
  public func holdingStill(at now: Date) -> HoldingStill? {
    waiting == nil ? .nothingToChange : nil
  }
  public func situation(at now: Date) -> Situation { person.situation }
  public func history() -> [PlanEvent] { [] }
  public func send(_ command: PlanCommand, at now: Date) async -> PlanAnswer { .done }
  public func questions(at now: Date) -> [PlanQuestion] { [] }
  public func facts(at now: Date) -> Facts { .standIn(person, at: now) }
  public func words(for offer: PlanOffer, name: String, at now: Date) -> OfferWords {
    OfferWords(
      title: Phrase("Change your plan?"), detail: nil, accept: Phrase("Yes"), keep: Phrase("No"))
  }
  public func healthAnswer() -> HealthAnswer {
    person.situation.contains(.healthCaution) ? .careful : .clear
  }
  public func opensCurtains() -> Bool { false }
  public func read(nights: [SleepDay], at now: Date) {}
  public func calendarTimes(lastEnd: Date?, firstStart: Date?, at now: Date) {}
  public func settle(at now: Date) async {}
}
