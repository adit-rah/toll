import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import TheDay

private struct Day {
  var now: Snapshot
  var today = Night(year: 2026, month: 12, day: 23)

  init(_ time: TimeOfDay = .init(14, 40), _ person: Person = People.losesTrack) {
    now = .standIn(person, at: time, night: Night(year: 2026, month: 12, day: 23))
    now.allowed[.calendar] = true
    var kept = DayKept()
    kept.carryOut(.pick(.calendar("w")), at: now.now, in: now.calendar)
    now.own.day = DayNow(
      kept: kept, calendars: [.init(id: "w", name: "Work"), .init(id: "h", name: "Home")],
      busy: [event(.init(9, 0), .init(11, 0)), event(.init(13, 0), .init(14, 0))]
        + [event(.init(15, 20), .init(16, 0))])
  }

  var busy: [DateInterval] {
    get { now.own.day?.busy ?? [] }
    set { now.own.day?.busy = newValue }
  }

  /// That time on the date itself.
  func at(_ time: TimeOfDay, _ day: Int = 0) -> Date {
    let night = today.adding(day, in: now.calendar)
    return now.calendar.date(
      from: DateComponents(
        year: night.year, month: night.month, day: night.day, hour: time.hour,
        minute: time.minute))!
  }

  func event(_ from: TimeOfDay, _ to: TimeOfDay) -> DateInterval {
    DateInterval(start: at(from), end: at(to))
  }

  mutating func send(_ command: DayCommand) {
    let (at, calendar) = (now.now, now.calendar)
    now.own.day?.kept.carryOut(command, at: at, in: calendar)
  }

  func gap(at time: TimeOfDay) -> Gap? {
    Gap.around(at(time), now.own.day?.busy ?? [], in: now.calendar)
  }
}

@Suite struct GapTests {
  @Test func untilTheNextEvent() {
    let day = Day()
    #expect(Gap.offered(day.now)?.end == day.at(.init(15, 20)))
  }

  /// What a widget is told ahead of time is what the page says when the time comes.
  @Test func todaysGapsAreTheSameOnesFromAnyMoment() {
    var morning = Day().now
    morning.now = Day().at(.init(7, 30))
    let all = Gap.today(morning)
    #expect(all.count == 2)
    for minutes in stride(from: 7 * 60 + 2, to: 22 * 60, by: 5) {
      var now = Day().now
      now.now = Day().at(TimeOfDay(minutes: minutes))
      let ahead = all.first { $0.offered.start <= now.now && now.now < $0.offered.end }
      #expect(Gap.offered(now) == ahead?.gap, "at \(minutes)")
    }
  }

  @Test func noMoreTodayOnceOneIsAnswered() {
    var day = Day()
    day.send(.notNow)
    #expect(Gap.today(day.now).isEmpty)
    day = Day()
    day.now.situation = [.newBaby]
    #expect(Gap.today(day.now).isEmpty)
    day = Day()
    day.now.allowed[.calendar] = nil
    #expect(Gap.today(day.now).isEmpty)
  }

  @Test func notWhenItIsNearlyOverOrDuringAnEvent() {
    let day = Day()
    #expect(day.gap(at: .init(15, 0)) != nil)
    #expect(day.gap(at: .init(15, 1)) == nil)
    #expect(day.gap(at: .init(13, 30)) == nil)
    #expect(day.gap(at: .init(14, 0)) != nil)
  }

  @Test func notBeforeTheFirstOrAfterTheLast() {
    let day = Day()
    #expect(day.gap(at: .init(8, 0)) == nil)
    #expect(day.gap(at: .init(16, 30)) == nil)
  }

  @Test func aShortOneIsNotOne() {
    var day = Day()
    day.busy = [
      day.event(.init(9, 0), .init(11, 0)), day.event(.init(11, 29), .init(12, 0)),
    ]
    #expect(day.gap(at: .init(11, 0)) == nil)
  }

  @Test func eventsThatOverlapAreOne() {
    var day = Day()
    day.busy = day.busy + [day.event(.init(13, 30), .init(15, 0))]
    #expect(day.gap(at: .init(14, 40)) == nil)
    #expect(day.gap(at: .init(15, 0)) == nil)
  }

  @Test func atMostOneADay() {
    var no = Day()
    no.send(.notNow)
    #expect(Gap.offered(no.now) == nil)
    no.now.now = no.at(.init(14, 40), 1)
    no.busy = no.busy.map {
      DateInterval(start: $0.start + 86_400, duration: $0.duration)
    }
    #expect(Gap.offered(no.now) != nil)
    var yes = Day()
    yes.send(.startTimer)
    #expect(yes.now.own.day?.kept.timer(at: yes.now.now) == yes.at(.init(14, 50)))
    #expect(Gap.offered(yes.now) == nil)
    yes.send(.endTimer)
    #expect(yes.now.own.day?.kept.timer(at: yes.now.now) == nil)
    #expect(Gap.offered(yes.now) == nil)
  }

  @Test func nothingWithoutThePickedCalendar() {
    var day = Day()
    day.now.allowed[.calendar] = false
    #expect(Gap.offered(day.now) == nil)
    day.now.allowed[.calendar] = nil
    #expect(Gap.offered(day.now) == nil)
    day = Day()
    day.send(.pick(.none))
    #expect(Gap.offered(day.now) == nil)
    day.send(.pick(.calendar("gone")))
    #expect(Gap.offered(day.now) == nil)
    day.now.own.day = nil
    #expect(Gap.offered(day.now) == nil)
  }

  @Test(arguments: [
    Situation.justTheLock, .newBaby, .hardTime, .ill, .away, .shifts, .somethingBig,
  ]) func neverIn(_ situation: Situation) {
    var day = Day(.init(21, 0))
    #expect(WhereItWent.mayTell(day.now))
    day.now.situation = situation
    #expect(!WhereItWent.mayTell(day.now))
    day = Day()
    day.now.situation = situation
    #expect(Gap.offered(day.now) == nil)
  }
}

@Suite struct WhereItWentTests {
  @Test func theThreeAddUpToTheDay() {
    for person in People.all {
      for hour in stride(from: 0, to: 24, by: 3) {
        var day = Day(.init(hour, 17), person)
        day.now.now = day.at(.init(hour, 17))
        let went = WhereItWent(day.now)
        let all = DaySlice.Kind.allCases.reduce(0) { $0 + went.minutes($1) }
        #expect(all == Int(went.to.timeIntervalSince(went.from) / 60), "\(person.id) \(hour)")
        #expect(all >= 0 && all < 25 * 60)
        #expect(zip(went.slices, went.slices.dropFirst()).allSatisfy { $0.kind != $1.kind })
      }
    }
  }

  @Test func workOnlyFromTheCalendarTheyPicked() {
    var day = Day(.init(21, 0))
    #expect(WhereItWent(day.now).minutes(.work) == 220)
    #expect(WhereItWent(day.now).knowsWork)
    day.send(.pick(.none))
    #expect(WhereItWent(day.now).minutes(.work) == 0)
    #expect(!WhereItWent(day.now).knowsWork)
  }

  @Test func whatIsStillToComeIsNotCounted() {
    var day = Day(.init(21, 0))
    day.busy = [day.event(.init(20, 0), .init(22, 0))]
    #expect(WhereItWent(day.now).minutes(.work) == 60)
  }

  @Test func aMeetingInFreeTimeIsWork() {
    var day = Day(.init(22, 45))
    let from = day.at(.init(21, 30))
    let line = PlanLine(.freeTime, at: .init(21, 30), ends: .init(22, 30), reason: .theyChose)
    day.now.tonight = Tonight(
      night: day.today, lines: [.init(line, at: from, ends: day.at(.init(22, 30)))])
    day.busy = []
    #expect(WhereItWent(day.now).minutes(.free) == 60)
    day.busy = [day.event(.init(22, 0), .init(22, 15))]
    let went = WhereItWent(day.now)
    #expect(went.minutes(.free) == 45)
    #expect(went.minutes(.work) == 15)
    #expect(went.slices.map(\.kind) == [.other, .free, .work, .free, .other])
  }

  @Test func onceAWeekInTheEvening() {
    var day = Day(.init(21, 0))
    #expect(WhereItWent.mayTell(day.now))
    day.send(.looked)
    #expect(!WhereItWent.mayTell(day.now))
    let noon = Day(.init(12, 0))
    #expect(!WhereItWent.mayTell(noon.now))
    var idle = Day(.init(21, 0))
    idle.busy = []
    #expect(!WhereItWent.mayTell(idle.now))
  }

  @Test func theDayTheClocksChange() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto")!
    var day = Day(.init(21, 0))
    for (month, date, hours) in [(3, 14, 14), (11, 7, 14)] {
      day.today = Night(year: 2027, month: month, day: date)
      day.now.calendar = calendar
      day.now.usual = UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7, 0)))
      day.now.now = day.at(.init(21, 0))
      let went = WhereItWent(day.now)
      #expect(went.to.timeIntervalSince(went.from) == Double(hours) * 3600)
    }
  }

  @Test func savedAndReadBackWithNoEventInIt() throws {
    var day = Day()
    day.send(.startTimer)
    day.send(.looked)
    let kept = try #require(day.now.own.day?.kept)
    #expect(kept.picked != nil && kept.answered != nil && kept.looked != nil && kept.timer != nil)
    let data = try JSONEncoder().encode(kept)
    #expect(try JSONDecoder().decode(DayKept.self, from: data) == kept)
    #expect(!String(decoding: data, as: UTF8.self).contains("busy"))
  }
}
