import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import HomePages

@Suite struct HomeOrderTests {
  private func home(hidden: Set<HomeOrder.Part>, daytime: Bool = false) -> Page {
    var now = at(18, 20, People.cantStopThinking)
    now.own[.homeOrder] = HomeOrder(hidden: hidden)
    if daytime {
      now.daytime = [
        DaytimeLock(
          id: UUID(), name: "Study", weekdays: [2, 3, 4, 5, 6], from: .init(9, 0),
          to: .init(17, 0))
      ]
    }
    return homePage(now)
  }

  private func cards(_ page: Page) -> [String] {
    page.parts.compactMap { if case .card(let card) = $0 { card.title.text } else { nil } }
  }

  @Test func hiddenTasksLeaveTheList() {
    let lines = { (page: Page) in page.rows.map(\.id) }
    #expect(lines(home(hidden: [])).contains("tomorrowsTasks"))
    #expect(!lines(home(hidden: [.tasks])).contains("tomorrowsTasks"))
    #expect(lines(home(hidden: Set(HomeOrder.Part.allCases))).contains("lock"))
  }

  @Test func daytimeLocksShowOnlyForSomeoneWhoAsked() {
    #expect(cards(home(hidden: [], daytime: true)).contains("Study lock"))
    #expect(!cards(home(hidden: [.daytimeLock], daytime: true)).contains("Study lock"))
  }
}
