import Foundation
import Promises
import StandIns
import Testing

@testable import Alarm

/// Ways an alarm might not ring, or ring when nobody wants it. Each test states a promise, and fails
/// while it doesn't hold.
struct RingBreakerTests {
  let phone = FakePhone()
  let calendar = People.losesTrack.calendar
  let friday = Night(year: 2026, month: 12, day: 25)

  private func update(_ now: Snapshot) async -> Snapshot {
    now.knowing(await Alarms(phone).update(for: now))
  }

  /// "Same as today" on Friday evening, then the alarm is taken out of the plan.
  @Test func anAlarmTakenOutOfThePlanDoesNotRingTomorrow() async {
    let choices = AlarmChoices(once: .init(friday, .init(7)))
    _ = await update(someone(18, on: friday, choices: choices))
    let now = await update(someone(20, on: friday, wake: nil, choices: choices))
    #expect(now.nextAlarm == .noAlarm)
    #expect(await phone.pass(now.now, to: moment(28, 12), in: calendar) == [])
  }

  /// One Saturday at 9:00 am, and a flight that evening. The app isn't opened after landing.
  @Test func aChangedMorningRingsByTheClockOfWhereTheyAre() async {
    let choices = AlarmChoices(once: .init(friday, .init(9)))
    let home = await update(someone(15, on: friday, choices: choices))
    #expect(home.nextAlarm == .on(moment(26, 9)))
    var there = calendar
    there.timeZone = TimeZone(identifier: "Europe/London") ?? .gmt
    let landed = moment(25, 23)
    let rang = await phone.pass(landed, to: landed + 86_400, in: there)
    #expect(rang.map { there.component(.hour, from: $0) } == [9])
  }

  /// One Monday was different. Nothing has to be opened for apps to lock, so the app may stay closed.
  @Test func afterOneChangedMorningTheOthersKeepRinging() async {
    let sunday = Night(year: 2026, month: 12, day: 27)
    let now = await update(someone(18, on: sunday, choices: .init(once: .init(sunday, .init(6)))))
    #expect(now.nextAlarm == .on(moment(28, 6)))
    let end = sunday.adding(8 * 7, in: calendar).date(at: .init(18), in: calendar) ?? now.now
    let rang = await phone.pass(now.now, to: end, in: calendar)
    let silent = (0..<56).map { sunday.adding($0, in: calendar) }.filter { night in
      !rang.contains { Night(containing: $0, in: calendar) == night }
    }
    #expect(silent == [], "\(silent.map { "\($0.month)/\($0.day)" })")
  }

  /// Someone who gets up after noon, with no lock on Friday and Saturday nights.
  @Test(arguments: [(TimeOfDay(5), TimeOfDay(12, 30)), (.init(9), .init(16))])
  func aNightWithNoLockStillHasItsAlarm(_ lock: TimeOfDay, _ wake: TimeOfDay) async {
    var now = someone(17, wake: wake, lock: lock)
    now.usual?.byWeekday[6] = nil
    now.usual?.byWeekday[7] = nil
    let read = await update(now)
    let rang = await phone.pass(now.now, to: now.after(days: 14, .init(17)), in: calendar)
    let days = Dictionary(grouping: rang) { calendar.component(.weekday, from: $0) }
    #expect(days.count == 7, "no alarm on some day of the week: \(days.keys.sorted())")
    #expect(rang.count == 14)
    if case .on(let ring) = read.nextAlarm { #expect(rang.first == ring) }
  }

  /// Tuesday nights unlock at 5:30 am, and the alarm goes with the unlock. The plan has one time for the
  /// week, 7:00 am, and says 5:30 am only on Tuesday itself. The app isn't opened that day.
  @Test func aWeekdayWithItsOwnTimesRingsThenEvenIfTheAppStaysClosed() async {
    let tuesday = Night(year: 2026, month: 12, day: 22)
    func evening(_ night: Night) -> Snapshot {
      var now = someone(18, on: night)
      now.usual?.byWeekday[3] = .init(lock: .init(21, 30), unlock: .init(5, 30))
      return now
    }
    var there = evening(tuesday)
    let line = PlanLine(.alarm, at: .init(5, 30), reason: .theyChose)
    there.tonight = Tonight(night: tuesday, lines: [.init(line, at: moment(23, 5, 30))])
    #expect(WakeTimes(there)?.next == moment(23, 5, 30))
    let monday = await update(evening(tuesday.adding(-1, in: calendar)))
    let rang = await phone.pass(monday.now, to: moment(23, 12), in: calendar)
    #expect(rang == [moment(22, 7), moment(23, 5, 30)])
  }

  /// iPhone didn't take the alarm away. It's still on its list, so it will ring.
  @Test func noAlarmIsSaidOnlyWhenIPhoneListsNone() async {
    actor Stuck: AlarmClock {
      var alarms: [HeldAlarm] = []
      func isAllowed() -> Bool? { true }
      func held() -> [HeldAlarm]? { alarms }
      func set(_ alarm: SetAlarm) -> Bool {
        alarms.append(HeldAlarm(id: alarm.id, rings: alarm.rings))
        return true
      }
      func cancel(_ id: UUID) {}
    }
    let alarms = Alarms(Stuck())
    _ = await alarms.update(for: someone(18))
    let now = someone(18, wake: nil)
    let read = now.knowing(await alarms.update(for: now))
    #expect(read.nextAlarm != .noAlarm)
  }

  /// Held: any change at any moment, and what rings next is what the page said.
  @Test(arguments: 0..<40)
  func whatRingsNextIsWhatWasSaid(_ seed: UInt64) async {
    var dice = Dice(seed: seed &+ 5_000)
    func roll(_ one: Int) -> Bool { Int.random(in: 0..<one, using: &dice) == 0 }
    let alarms = Alarms(phone)
    var wake: TimeOfDay? = .init(7)
    var choices = AlarmChoices()
    // Across the clocks going forward on March 14, 2027.
    var at = moment(8, 12, 7, month: 3, year: 2027)
    var said = NextAlarm.unknown
    var story = "\(seed):"
    for _ in 0..<80 {
      let next = at + Double(Int.random(in: 1..<14, using: &dice)) * 1800
      let rang = await phone.pass(at, to: next, in: calendar)
      switch said {
      case .on(let ring):
        #expect(rang.first == (ring > at && ring <= next ? ring : nil), "\(story)")
      case .noAlarm: #expect(rang == [], "\(story)")
      default: break
      }
      at = next
      if roll(6) { wake = roll(4) ? nil : .init(Int.random(in: 0..<24, using: &dice), 15) }
      if roll(6) { choices.weekend = roll(3) ? nil : .init(Int.random(in: 5..<12, using: &dice)) }
      if roll(5) {
        let night = Night(containing: at, in: calendar)
        choices.once = .init(night, roll(3) ? nil : .init(Int.random(in: 4..<12, using: &dice)))
      }
      let now = snapshot(at, wake: wake, choices: choices)
      said = now.knowing(await alarms.update(for: now)).nextAlarm
      story += " \(now.clock(at).minutes) \(String(describing: wake?.minutes))"
    }
  }
}
