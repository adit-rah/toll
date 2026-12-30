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

  private func cards(_ now: Snapshot) -> [Card] {
    home(now).parts.compactMap { if case .card(let card) = $0 { card } else { nil } }
  }

  @Test func aFullWeekIsSaidOnMondayUntilItIsPutAway() {
    #expect(cards(week(21)).map(\.title.text.plain) == ["A full week"])
    #expect(cards(week(22)).isEmpty)
    #expect(cards(week(21, said: true)).isEmpty)
  }

  @Test func bothButtonsPutItAwayAndOneStopsTheWaiting() {
    var state = Home.State()
    let ok = Home.tap(.tap("week-ok"), on: .tonight, &state, week(21))
    let dont = Home.tap(.tap("week-dont-wait"), on: .tonight, &state, week(21))
    #expect(ok.count == 1 && dont.count == 2 && dont.last == .send(.plan(.dontWait)))
  }
}
