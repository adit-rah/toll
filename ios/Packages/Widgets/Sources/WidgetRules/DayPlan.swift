import Foundation
import Messages
import Promises

/// The plan as far as the widget has it: the times in its day, and no more. It's asked and changes
/// nothing. A widget's button that changes the plan runs in the app, with the plan itself.
public struct DayPlan: PlanPart {
  let day: WidgetDay?

  private let calendar: Calendar

  private let size: WidgetSize

  /// The messages must ask the same plan the card is made from, so the size is given here too: what
  /// a size mustn't say, its plan doesn't know.
  public init(_ day: WidgetDay?, calendar: Calendar, size: WidgetSize = .large) {
    var day = day
    if !size.saysHealth {
      day?.slept = nil
      day?.test = nil
    }
    self.day = day
    self.calendar = calendar
    self.size = size
  }

  public func canRead() -> Bool { true }
  public func plan(at now: Date) -> Plan? { nil }

  public func tonight(_ night: Night) -> Tonight? {
    guard let found = day?.days.first(where: { $0.night == night }) else { return nil }
    let written = day?.tasksWritten == night
    let kept = found.lines.filter {
      $0.line != .tomorrowsTasks || (size.asksForMore && !written)
    }
    let lines = kept.map {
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
    if opensCurtains() {
      facts[.opensCurtains] = Fact(true, source: .told, asOf: now)
    }
    if day?.wentOutside == Night(containing: now, in: calendar) {
      facts[.beenOutside] = Fact(true, source: .told, asOf: now)
    }
    if let slept = day?.slept, slept.night == Night(containing: now, in: calendar) {
      facts[.lastNightMinutes] = Fact(slept.minutes, source: .measured(nights: 1), asOf: now)
    }
    if let test = day?.test, calendar.isDate(test.on, inSameDayAs: now) {
      let told = { (value: String) in Fact(value, source: .told, asOf: now) }
      facts[.testHabit] = told(test.habit)
      if let at = test.at { facts[.testAt] = Fact(at, source: .told, asOf: now) }
      // The line's own count isn't shown, and it isn't said without one.
      facts[.testDay] = Fact(1, source: .told, asOf: now)
      facts[.testDays] = Fact(1, source: .told, asOf: now)
      facts[.testHabits] = Fact([test.habit], source: .told, asOf: now)
    }
    return facts
  }
  /// The widget can't see the answer. It takes the careful one unless the app said otherwise.
  public func healthAnswer() -> HealthAnswer { day?.mayGetUp == true ? .clear : .careful }
  public func words(for offer: PlanOffer, name: String, at now: Date) -> OfferWords {
    let none = Phrase("")
    return OfferWords(title: none, detail: nil, accept: none, keep: none)
  }
  public func opensCurtains() -> Bool { day?.opensCurtains == true }
  public func read(nights: [SleepDay], at now: Date) {}
  public func calendarTimes(lastEnd: Date?, firstStart: Date?, at now: Date) {}
  public func settle(at now: Date) async {}
}
