import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D151 (#271): a night takes the hours of the evening it begins on. Thursday night is a weeknight
/// whether sleep starts at 11:30 pm or 12:30 am, and Friday and Saturday nights take the weekend's
/// hours whatever side of midnight sleep starts. With "Different on weekends" and a bed after
/// midnight, Thursday night took Friday's hours and Saturday night took Sunday's.
struct WeekdayNightTests {
  /// Weeknight and weekend beds either side of midnight, as people set them, with their wakes.
  static let beds: [(week: TimeWindow, weekend: TimeWindow)] = [
    (
      TimeWindow(start: time(22, 30), end: time(6, 30)),
      TimeWindow(start: time(23, 30), end: time(8))
    ),
    (TimeWindow(start: time(23, 30), end: time(7)), TimeWindow(start: time(0, 30), end: time(9))),
    (TimeWindow(start: time(0), end: time(7)), TimeWindow(start: time(0, 30), end: time(9, 30))),
    (TimeWindow(start: time(0), end: time(7)), TimeWindow(start: time(1, 30), end: time(10))),
    (TimeWindow(start: time(0, 30), end: time(8)), TimeWindow(start: time(23), end: time(8))),
    (TimeWindow(start: time(1), end: time(8, 30)), TimeWindow(start: time(2), end: time(10, 30))),
  ]
  /// Before and after sleep: none, a start that stays after midnight, one that crosses it back.
  static let buffers: [(before: Int, after: Int)] = [(0, 0), (15, 0), (30, 15), (60, 15), (90, 30)]

  /// Sunday 13 Dec 2026 to Monday 21 Dec: every weekday boundary, Sun→Mon and Thu→Fri→Sat→Sun.
  static let evenings = (13...21).map { date(2026, 12, $0, 0) }

  static func weekend(_ evening: Date) -> Bool {
    Weekday.weekendNights.contains(Weekday(of: evening, calendar: london))
  }

  /// The lock the evening should get: bed on the evening, or the day after it for a bed after
  /// midnight, `before` earlier; wake the next morning, `after` later.
  static func expected(_ sleep: TimeWindow, evening: Date, before: Int, after: Int)
    -> TimeWindow.Night
  {
    func at(_ time: ClockTime, dayAfter: Bool) -> Date {
      evening.addingTimeInterval(
        (dayAfter ? 86_400 : 0) + TimeInterval(time.minuteOfDay * 60))
    }
    let bed = at(sleep.start, dayAfter: sleep.bedAfterMidnight)
    return TimeWindow.Night(
      start: bed.addingTimeInterval(TimeInterval(-before * 60)),
      end: at(sleep.end, dayAfter: true).addingTimeInterval(TimeInterval(after * 60)))
  }

  /// Every lock that begins in the evening's night, noon to noon.
  static func locks(_ lock: WeeklySchedule, evening: Date) -> [TimeWindow.Night] {
    let noon = evening.addingTimeInterval(12 * 3600)
    return lock.occurrences(around: evening, offsets: -1...2, calendar: london)
      .filter { $0.start >= noon && $0.start < noon.addingTimeInterval(86_400) }
  }

  static func check(_ schedule: WeeklySchedule, _ week: TimeWindow, _ weekend: TimeWindow) {
    for (before, after) in buffers {
      let lock = schedule.locking(before: before, after: after)
      for evening in evenings {
        let sleep = Self.weekend(evening) ? weekend : week
        let want = expected(sleep, evening: evening, before: before, after: after)
        #expect(
          locks(lock, evening: evening) == [want],
          "\(Copy.shortWeekday(evening, in: london)) night, \(week.start) / \(weekend.start), \(before) before"
        )
      }
    }
  }

  /// Health's usual times, weekends apart: the schedule setup is offered.
  @Test(arguments: beds.indices)
  func healthsScheduleGivesEachEveningItsHours(_ index: Int) {
    let (week, weekend) = Self.beds[index]
    let estimate = SleepEstimate(
      nights: 14, usual: .init(asleep: week.start, wake: week.end),
      weekends: .init(asleep: weekend.start, wake: weekend.end))
    Self.check(estimate.schedule, week, weekend)
  }

  /// What setup and Settings › Sleep save.
  @Test(arguments: beds.indices)
  func theNightsScheduleGivesEachEveningItsHours(_ index: Int) {
    let (week, weekend) = Self.beds[index]
    Self.check(.nights(week, weekends: weekend), week, weekend)
  }

  /// Every night alike: a bed after midnight changes nothing, every day being one of its days.
  @Test func everyNightAlikeIsUnchanged() {
    let window = TimeWindow(start: time(0, 30), end: time(8))
    #expect(WeeklySchedule.nights(window, weekends: nil) == .everyDay(window))
    Self.check(.nights(window, weekends: nil), window, window)
  }

  /// The founder's report: asleep at midnight on weeknights, later at weekends. On Thursday
  /// evening Tonight said the weekend's "apps open at".
  @Test func thursdayEveningSaysTheWeeknightsWake() {
    var state = setUp()
    state.setupFinishedAt = date(2026, 12, 1, 20)
    state.trial.purchased = true
    state.after = .growing(from: 15, to: 30)
    state.blocks[0].schedule = .nights(
      TimeWindow(start: time(0), end: time(7)), weekends: TimeWindow(start: time(1), end: time(9)))
    func line(_ day: Int) -> String? {
      let snapshot = HomeSnapshot(
        state: state, log: [], now: date(2026, 12, day, 20), calendar: london)
      guard case .tonight(_, let detail) = snapshot.hero else { return nil }
      return detail
    }
    #expect(line(16) == "At home · apps open at 7:15\u{202F}am")  // Wednesday
    #expect(line(17) == "At home · apps open at 7:15\u{202F}am")  // Thursday
    #expect(line(18) == "At home · apps open at 9:15\u{202F}am")  // Friday
    #expect(line(19) == "At home · apps open at 9:15\u{202F}am")  // Saturday
    #expect(line(20) == "At home · apps open at 7:15\u{202F}am")  // Sunday
  }

  /// The heads-up and Dawn's reminder read the same rules: one each evening, at its own hours.
  @Test func theHeadsUpAndDawnFollowTheEvening() {
    let week = TimeWindow(start: time(23, 45), end: time(7))
    let weekend = TimeWindow(start: time(0, 45), end: time(9))
    var state = setUp()
    state.setupFinishedAt = date(2026, 12, 1, 20)
    state.trial.purchased = true
    state.gap = .growing(from: 30, to: 60)
    state.dawn = Dawn(on: true, reminder: true)
    state.blocks[0].schedule = .nights(week, weekends: weekend)
    for evening in Self.evenings.dropLast() {
      let noon = evening.addingTimeInterval(12 * 3600)
      let sleep = Self.weekend(evening) ? weekend : week
      let lock = Self.expected(sleep, evening: evening, before: 30, after: 0)
      let headsUp = HeadsUp.nights(state, screenTime: true, now: noon, calendar: london).first
      #expect(headsUp?.start == lock.start)
      #expect(headsUp?.end == lock.end)
      let dawn = DawnReminder.schedule(
        state, oled: true, permission: .allowed, now: noon, calendar: london)
      #expect(dawn.first?.at == lock.start.addingTimeInterval(30 * 60))
    }
  }

  /// The free nights count one night an evening: none twice, none missed. Filed on the evenings, a
  /// weeknight bed before midnight and a weekend one after it gave Thursday two nights and
  /// Saturday none.
  @Test func theFreeNightsAreOneAnEvening() {
    let schedule = WeeklySchedule.nights(
      TimeWindow(start: time(23, 30), end: time(7)),
      weekends: TimeWindow(start: time(0, 30), end: time(9)))
    let keys = Trial.nightKeys(
      since: date(2026, 12, 14, 15), sleep: schedule, calendar: london, config: .defaults)
    #expect(keys == (14...20).map { date(2026, 12, $0, 0) })
  }

  /// A night's rule is chosen by its evenings and filed by the day its sleep starts, for every
  /// bed through the day: from noon it's that evening, before noon the day after.
  @Test func aRuleKeepsItsEveningsAtEveryBed() {
    for minute in stride(from: 0, to: 1440, by: 15) {
      let window = TimeWindow(
        start: ClockTime(hour: minute / 60, minute: minute % 60), end: time(12))
      for day in Weekday.allCases {
        let rule = WeeklySchedule.Rule(nights: [day], window: window)
        #expect(rule.nights == [day])
        #expect(rule.days == [minute < 720 ? day.next : day])
      }
    }
  }

  /// The editor's bed moved across midnight keeps the night's evenings and moves its days.
  @Test func movingTheBedAcrossMidnightKeepsTheNights() {
    let before = WeeklySchedule.Rule(
      nights: Weekday.weekendNights, window: TimeWindow(start: time(23, 30), end: time(9)))
    #expect(before.days == Weekday.weekendNights)
    let after = before.night(TimeWindow(start: time(0, 30), end: time(9)))
    #expect(after.days == [.saturday, .sunday])
    #expect(after.nights == Weekday.weekendNights)
    #expect(after.night(before.window) == before)
    #expect(TimeWindow(start: time(0, 30), end: time(9)).endsNextDay)
  }

  /// Blocks names the night's evenings: weeknights at 12:30 am are "Weekdays", not Tue to Sat.
  @Test func blocksNamesTheNightsEvenings() {
    let schedule = WeeklySchedule(rules: [
      .init(nights: Weekday.weekdays, window: TimeWindow(start: time(0, 30), end: time(8)))
    ])
    #expect(BlocksSnapshot.days(schedule, nights: true) == Copy.Home.weekdays)
    #expect(
      BlocksSnapshot.days(
        .nights(usual, weekends: TimeWindow(start: time(1), end: time(9))), nights: true)
        == Copy.Home.weekendsDiffer)
  }
}
