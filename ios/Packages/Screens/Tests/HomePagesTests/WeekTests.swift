import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import HomePages

@Suite struct HomeWeekTests {
  private static let monday = Night(year: 2026, month: 12, day: 28)

  private func week(_ day: Int, said: Bool = false) -> Snapshot {
    var now = Snapshot.standIn(
      People.losesTrack, at: TimeOfDay(13, 0), night: Night(year: 2026, month: 12, day: day))
    now.facts[.fullWeek] = Fact(Self.monday, source: .told, asOf: now.now)
    now.facts[.fullWeekDays] = Fact(4, source: .told, asOf: now.now)
    if said { now.own[.init("calendarSaidWeek")] = Self.monday }
    return now
  }

  private func isSaid(_ now: Snapshot) -> Bool { home(now).rows.contains { $0.id == "full-week" } }

  @Test func aFullWeekIsSaidOnMondayUntilItIsPutAway() {
    #expect(isSaid(week(21)))
    #expect(!isSaid(week(22)))
    #expect(!isSaid(week(21, said: true)))
  }

  @Test func bothButtonsPutItAwayAndOneStopsTheWaiting() {
    var home = Home.State()
    #expect(Home.tap(.tap("full-week"), on: .tonight, &home, week(21)) == [.go(.fullWeek)])
    let page = sheet(.fullWeek, week(21))
    #expect(page.title?.text == "A full week")
    #expect(page.lead?.text.hasPrefix("4 long days in your calendar.") == true)
    #expect(page.buttons == ["OK", "Don’t wait"])
    var state = TonightSheets.State()
    let ok = TonightSheets.tap(.tap("week-ok"), on: .fullWeek, &state, week(21))
    let dont = TonightSheets.tap(.tap("week-dont-wait"), on: .fullWeek, &state, week(21))
    #expect(ok.count == 2 && ok.last == .close)
    #expect(dont == [ok[0], .send(.plan(.dontWait)), .close])
  }
}
