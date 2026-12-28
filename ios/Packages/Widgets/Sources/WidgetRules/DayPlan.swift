import Foundation
import Messages
import Promises

/// The plan as far as the widget has it: the times in its day, and no more. It's asked and changes
/// nothing. A widget's button that changes the plan runs in the app, with the plan itself.
public struct DayPlan: PlanPart {
  let day: WidgetDay?

  private let calendar: Calendar

  public init(_ day: WidgetDay?, calendar: Calendar) {
    self.day = day
    self.calendar = calendar
  }

  public func canRead() -> Bool { true }
  public func plan(at now: Date) -> Plan? { nil }

  public func tonight(_ night: Night) -> Tonight? {
    guard let found = day?.days.first(where: { $0.night == night }) else { return nil }
    let lines = found.lines.map {
      Tonight.Moment(PlanLine($0.line, at: nil, reason: .theyChose), at: $0.at, ends: $0.ends)
    }
    return Tonight(night: night, lines: lines)
  }

  public func offer(at now: Date) -> PlanOffer? {
    guard let asked = day?.lateEvent, now < asked.ends else { return nil }
    return PlanOffer(id: asked.offer, change: .lateEvent(lock: asked.lock), ends: asked.ends)
  }

  public func holdingStill(at now: Date) -> HoldingStill? { nil }
  public func situation(at now: Date) -> Situation { .notKnown }
  public func history() -> [PlanEvent] { [] }
  public func send(_ command: PlanCommand, at now: Date) async -> PlanAnswer {
    .notApplied(.readOnly)
  }
  public func questions(at now: Date) -> [PlanQuestion] { [] }
  public func facts(at now: Date) -> Facts {
    var facts = Facts()
    if day?.wentOutside == Night(containing: now, in: calendar) {
      facts[.beenOutside] = Fact(true, source: .told, asOf: now)
    }
    if let slept = day?.slept, slept.night == Night(containing: now, in: calendar) {
      facts[.lastNightMinutes] = Fact(slept.minutes, source: .measured(nights: 1), asOf: now)
    }
    return facts
  }
  /// The widget can't see the answer. It takes the careful one unless the app said otherwise.
  public func healthAnswer() -> HealthAnswer { day?.mayGetUp == true ? .clear : .careful }
  public func words(for offer: PlanOffer, name: String, at now: Date) -> OfferWords {
    let none = Phrase("")
    return OfferWords(title: none, detail: nil, accept: none, keep: none)
  }
  public func opensCurtains() -> Bool { false }
  public func read(nights: [SleepDay], at now: Date) {}
  public func calendarTimes(lastEnd: Date?, firstStart: Date?, at now: Date) {}
  public func settle(at now: Date) async {}
}
