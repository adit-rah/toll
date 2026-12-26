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

  @Test func itAsksOnceAfterAnEarlyStartAndNeverAgain() {
    let keeper = DayKeeper(folder.context, phone: phone)
    #expect(keeper.due(in: evening()) == nil)
    #expect(keeper.due(in: early(evening())) != nil)
    #expect(keeper.due(in: early(evening())) == nil)
    let again = DayKeeper(folder.context, phone: phone)
    #expect(again.due(in: early(evening())) == nil)
  }

  @Test func itDoesNotAskInTheFirstWeekOrOnceAnswered() {
    let keeper = DayKeeper(folder.context, phone: phone)
    var first = early(evening())
    first.past = Array(first.past.prefix(3))
    #expect(keeper.due(in: first) == nil)
    phone.allowed = false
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
