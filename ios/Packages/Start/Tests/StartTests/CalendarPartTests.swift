import Alarm
import Foundation
import Promises
import SavedFiles
import StandIns
import Start
import Testing

@testable import StartKeepers

/// A December evening, two weeks in.
private func evening() -> Snapshot {
  var now = Snapshot.standIn(
    People.losesTrack, at: TimeOfDay(18, 0), night: Night(year: 2026, month: 12, day: 23))
  let tonight = Night(containing: now.now, in: now.calendar)
  now.past = (1...8).map {
    PastNight(
      tonight.adding(-$0, in: now.calendar),
      NightRecord(
        night: tonight.adding(-$0, in: now.calendar), planned: nil, start: .onTime, end: .onTime,
        version: 0))
  }
  return now
}

private func early(_ now: Snapshot) -> Snapshot {
  var now = now
  let tonight = Night(containing: now.now, in: now.calendar)
  now.own[.alarm] = AlarmChoices(once: .init(tonight, TimeOfDay(5, 0)))
  return now
}

@MainActor struct CalendarPartTests {
  private let folder = Folder()
  private let phone = PretendDay()

  @Test func itNeverOpensThePageByItself() {
    let keeper = DayKeeper(folder.context, phone: phone)
    #expect(keeper.due(in: early(evening())) == nil)
  }

  @Test func aNoIsRemembered() async throws {
    let keeper = DayKeeper(folder.context, phone: phone)
    let no = try OwnCommand(OwnState.calendarPart, true)
    #expect(await keeper.carryOut(.own(no), at: evening().now) == .done)
    var shown = evening()
    DayKeeper(folder.context, phone: phone).fill(&shown)
    #expect(shown.own.calendarDeclined == true)
    #expect(keeper.due(in: early(evening())) == nil)
  }

  @Test func oftenStartingEarlyIsSaidForHomeToAskAbout() {
    let keeper = DayKeeper(folder.context, phone: phone)
    phone.allowed = true
    var now = evening()
    now.usual = UsualHours(every: .init(lock: .init(23), unlock: .init(9)))
    let day = now.calendar.startOfDay(for: now.now)
    phone.all = (1...20).map {
      DateInterval(start: day.addingTimeInterval(Double(-$0 * 24 + 8) * 3600), duration: 3600)
    }
    keeper.fill(&now)
    #expect(now.own[OwnKey<Bool>("startsEarlyOften")] == true)
  }

  @Test func theSignsAreAskedUntilTheyHaveBeen() {
    let keeper = HealthKeeper(kept: folder.context.kept, files: folder.context.files)
    var own = OwnState()
    keeper.write(into: &own)
    #expect(own[OwnKey<Bool>("signsNotAsked")] == true)
  }

  @Test func itTellsThePlanTimesAlone() {
    let keeper = DayKeeper(folder.context, phone: phone)
    let now = evening()
    #expect(keeper.calendarTimes(now) == nil && keeper.tellsPlan(now).isEmpty)
    phone.allowed = true
    let day = now.calendar.startOfDay(for: now.now)
    let tonight = DateInterval(start: day.addingTimeInterval(20 * 3600), duration: 3600)
    let morning = DateInterval(start: day.addingTimeInterval((24 + 7) * 3600), duration: 3600)
    phone.all = [tonight, morning]
    let times = keeper.calendarTimes(now)
    #expect(times?.lastEnd == tonight.end && times?.firstStart == morning.start)
    #expect(
      keeper.tellsPlan(now) == [
        .calendarWeek([
          DateInterval(start: tonight.start, end: tonight.end),
          DateInterval(start: morning.start, end: morning.end),
        ])
      ])
  }
}

/// The calendar's first start tomorrow, as pages and messages are given it.
@MainActor struct FirstStartTomorrowTests {
  private let folder = Folder()
  private let phone = PretendDay()
  private let tomorrow = FactKey<TimeOfDay>("tomorrow.firstStart")

  private func said(_ keeper: DayKeeper, in now: Snapshot) -> TimeOfDay? {
    var shown = now
    keeper.fill(&shown)
    return shown.facts.value(tomorrow, at: shown.now)
  }

  private func event(_ hours: Double, after now: Snapshot) -> DateInterval {
    let day = now.calendar.startOfDay(for: now.now)
    return DateInterval(start: day.addingTimeInterval(hours * 3600), duration: 3600)
  }

  @Test func itIsSaidOnlyWithTheCalendarAllowed() async {
    let keeper = DayKeeper(folder.context, phone: phone)
    let now = evening()
    phone.all = [event(24 + 8, after: now)]
    await keeper.readAhead(at: now.now, in: now.calendar)
    #expect(said(keeper, in: now) == nil)
    phone.allowed = true
    await keeper.readAhead(at: now.now, in: now.calendar)
    #expect(said(keeper, in: now) == TimeOfDay(8))
    // Taken away, it's gone at the next look, before anything is read again.
    phone.allowed = false
    #expect(said(keeper, in: now) == nil)
  }

  @Test func itGoesWithTheEvent() {
    let keeper = DayKeeper(folder.context, phone: phone)
    let now = evening()
    phone.allowed = true
    phone.all = [event(24 + 8, after: now)]
    _ = keeper.calendarTimes(now)
    #expect(said(keeper, in: now) == TimeOfDay(8))
    phone.all = []
    phone.changed()
    #expect(said(keeper, in: now) == nil)
    _ = keeper.calendarTimes(now)
    #expect(said(keeper, in: now) == nil)
  }

  @Test func itIsTomorrowsAndEndsWithTheDay() {
    let keeper = DayKeeper(folder.context, phone: phone)
    var now = evening()
    phone.allowed = true
    phone.all = [event(24 + 8, after: now)]
    _ = keeper.calendarTimes(now)
    now.now = now.now.addingTimeInterval(7 * 3600)
    #expect(said(keeper, in: now) == nil)
    // That morning, asked again, it's today's and not said.
    _ = keeper.calendarTimes(now)
    #expect(said(keeper, in: now) == nil)
  }
}
