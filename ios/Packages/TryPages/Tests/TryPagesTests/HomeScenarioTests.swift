import Foundation
import FriendsPages
import HomePages
import Pages
import Promises
import Testing

@testable import TryPages

@MainActor @Suite struct HomeScenarioTests {
  private func app(_ name: String) throws -> StandInApp {
    let opened = Date(timeIntervalSince1970: 0)
    return StandInApp(try #require(Scenario(name)), clock: { opened })
  }

  private func words(_ page: Page) -> String {
    String(describing: page).replacingOccurrences(of: "\u{a0}", with: " ")
  }

  @Test func aFullWeekCanBePictured() throws {
    let now = try app("page-tonight+0800+full-week+slept").snapshot()
    #expect(words(Home.page(.tonight, Home.start(.tonight, now), now)).contains("A full week"))
  }

  @Test func goingOutsideCanBePictured() throws {
    let now = try app("page-tonight+0700+been-outside").snapshot()
    #expect(now.facts.value(FactKey<Bool>("outside.today"), at: now.now) == true)
  }

  @Test func goodnightTogetherCanBePictured() throws {
    let now = try app("page-turned-in+2315+locked+together").snapshot()
    let page = FriendPages.page(.turnedIn, FriendPages.start(.turnedIn, now), now)
    #expect(words(page).contains("You and "))
  }
}
