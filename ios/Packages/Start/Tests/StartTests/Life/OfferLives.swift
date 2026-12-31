import Foundation
import Promises
import StageRules
import Testing

@testable import Start

/// Weeks of someone's nights, lived with the real plan and lock until the plan offers a change.
@MainActor final class OfferLife {
  /// Falls asleep and wakes, in minutes from the evening's midnight before.
  typealias Slept = (asleep: Double, wake: Double)
  typealias Sleeps = @Sendable (Int, Int) -> Slept

  let someone: Someone
  private let nights: Sleeps
  let phoneDay = PretendDay()
  private(set) var day = 0

  /// Asleep at 11:30 pm and up at 7:30.
  nonisolated static let steady: Sleeps = { _, _ in (23.5 * 60, 31.5 * 60) }

  /// 7 April 2026, away from any change of the clocks. `sleeps` gets the day and its weekday,
  /// 1 being Sunday. Days before setup are negative.
  init(
    month: Int = 4, day: Int = 7, _ sleeps: @escaping Sleeps = OfferLife.steady
  ) {
    nights = sleeps
    someone = Someone()
    phoneDay.allowed = true
    someone.calendarPhone = phoneDay
    let start = DateComponents(year: 2026, month: month, day: day, hour: 20)
    someone.now = someone.iPhone.calendar.date(from: start) ?? someone.now
    someone.hasDoors = true
    for back in (1...28).reversed() { slept(-back) }
  }

  var calendar: Calendar { someone.iPhone.calendar }
  private lazy var first = calendar.startOfDay(for: someone.now)

  private func slept(_ day: Int) {
    let evening = calendar.date(byAdding: .day, value: day, to: first) ?? first
    let night = nights(day, calendar.component(.weekday, from: evening))
    let sleep = SleepDay(
      asleep: evening.addingTimeInterval(night.asleep * 60),
      wake: evening.addingTimeInterval(night.wake * 60), zone: calendar.timeZone.identifier,
      from: .sleep)
    someone.iPhone.set { $0.slept.append(sleep) }
  }

  func setUp(health: String = "none", keeps: [String] = ["losesTrack"]) async {
    await someone.launch()
    await someone.tap("begin")
    await someone.tap("hang")
    for one in keeps { await someone.act(.choose("keeps", one)) }
    await someone.tap("answered")
    if someone.controls.contains(.tap("health")) { await someone.tap("health") }
    // Their own nights, as Apple Health has them.
    if let found = someone.page?.main?.id { await someone.tap(found) }
    var dice = LifeDice(state: 1)
    await someone.setUp(&dice, from: true)
    someone.open(PageID("health-check"))
    await someone.tap(health)
    await someone.host.settled()
  }

  /// Set up and living, on an evening with these in the calendar, with the question's page open.
  static func evening(
    _ events: [Double], month: Int = 4, day: Int = 7, _ sleeps: @escaping Sleeps = OfferLife.steady
  ) async -> OfferLife {
    let life = OfferLife(month: month, day: day, sleeps)
    await life.setUp()
    _ = await life.someone.host.carryOut(.send(.plan(.add(.alarm))))
    await life.nextDay()
    await life.calendarChanges(to: events)
    life.someone.open(PageID("offer"))
    return life
  }

  /// An event from this hour of today, for an hour. Past 24 is tomorrow.
  func event(_ hours: Double) {
    let day = calendar.date(byAdding: .day, value: hours < 24 ? 0 : 1, to: someone.now)
    let minutes = Int(hours * 60) % (24 * 60)
    let start = calendar.date(
      bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day ?? someone.now)
    phoneDay.all.append(DateInterval(start: start ?? someone.now, duration: 3600))
  }

  /// The calendar says that it changed.
  func calendarChanges(to hours: [Double]) async {
    phoneDay.all = []
    hours.forEach(event)
    phoneDay.changed()
    await someone.front()
    await someone.host.settled()
  }

  /// To 8 pm the next day, with last night's sleep in Apple Health.
  func nextDay(opens: Bool = true) async {
    someone.wait(till: 12)
    slept(day)
    day += 1
    someone.wait(till: 20)
    guard opens else { return }
    await someone.host.readSleep()
    await someone.front()
    await someone.host.settled()
  }

  /// How long they usually sleep on a weeknight, in minutes, less what one night differs by.
  var sleeps: Int {
    let night = nights(max(day, 1), 2)
    return Int(night.wake - night.asleep) - 10
  }

  var offer: PlanOffer? { someone.host.snapshot().offer }

  /// Lives on until the plan offers this. Any other offer gets `other`.
  func live(until name: String, days: Int = 62, other: Bool = false) async -> Bool {
    for _ in 0..<days {
      // Most changes are looked at once a week.
      let weekday = calendar.component(.weekday, from: someone.now)
      await nextDay(opens: weekday == 7)
      guard weekday == 7, let offer else { continue }
      if Self.name(offer.change) == name { return true }
      await answer(other)
    }
    return false
  }

  /// By the taps: Home's line if it's the offer, else its page.
  @discardableResult func answer(_ yes: Bool) async -> Bool {
    someone.open(.tonight)
    // The messages have their line ready once a page has been drawn.
    _ = someone.host.snapshot()
    let now = someone.host.snapshot()
    let line = now.facts.value(FactKey<Message>("home.question"), at: now.now)
    let byHome = line?.id.hasPrefix("offer-") == true
    if byHome { await someone.tap("question") } else { someone.open(PageID("offer")) }
    await someone.tap(yes ? "accept" : "keep")
    await someone.host.settled()
    return byHome
  }

  static func name(_ change: PlanChange) -> String {
    String("\(change)".prefix { $0.isLetter })
  }

  /// The words on Home, or on the page they're at.
  var home: [String] {
    someone.open(.tonight)
    _ = someone.host.snapshot()
    return someone.page?.shown ?? []
  }
  var words: String { (someone.page?.shown ?? []).joined(separator: "|") }

  /// As a page writes it.
  static func written(_ time: TimeOfDay) -> String {
    if time.minutes == 0 { return "midnight" }
    let hour = (time.hour + 11) % 12 + 1
    return "\(hour):\(String(format: "%02d", time.minute)) \(time.hour < 12 ? "am" : "pm")"
  }

  /// Lives through a night with the lock's timers, and checks that apps are locked from the lock to the
  /// unlock and no longer.
  func night(_ what: String) {
    guard let span = someone.status.span else {
      Issue.record("\(what): no night")
      return
    }
    #expect(span.unlock.timeIntervalSince(span.lock) <= 14 * 3600, "\(what)")
    for (moment, shut) in [
      (span.lock.addingTimeInterval(-60), false), (span.lock.addingTimeInterval(60), true),
      (span.unlock.addingTimeInterval(-60), true), (span.unlock.addingTimeInterval(60), false),
    ] where moment > someone.now {
      someone.wait(until: moment)
      #expect(someone.iPhone.isShut == shut, "\(what) at \(someone.clock)")
    }
  }

  func times(_ span: Span?) -> [TimeOfDay] {
    guard let span else { return [] }
    return [span.lock, span.unlock].map { date in
      let at = calendar.dateComponents([.hour, .minute], from: date)
      return TimeOfDay(at.hour ?? 0, at.minute ?? 0)
    }
  }
}
