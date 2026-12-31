import AllPages
import Foundation
import Pages
import Promises
import StageRules
import Testing

@testable import TryPages

/// What Tonight led to straight away is still at most one tap further off, whatever else it has to say.
@MainActor @Suite struct AsFewTapsTests {
  private func snapshot(_ name: String) throws -> Snapshot {
    let scenario = try #require(Scenario(name), "\(name)")
    return StandInApp(scenario) { Date(timeIntervalSince1970: 1_798_068_000) }.snapshot()
  }

  /// The rows and the big time, which are what opens a page.
  private func openers(_ page: Page) -> [String] {
    page.parts.flatMap { part -> [String] in
      switch part {
      case .rows(let rows), .group(_, let rows): rows.map(\.id)
      case .bigTime(_, _, _, _, let opens): opens.map { [$0] } ?? []
      default: []
      }
    }
  }

  private func pages(within taps: Int, _ now: Snapshot) throws -> Set<PageID> {
    var here = [try #require(Journey(AllPages.list, at: .tonight, now))]
    for tab in [Page.Tab.sleep, .friends, .settings] where taps > 0 {
      var there = here[0]
      there.show(tab, now)
      here.append(there)
    }
    var seen = Set(here.map(\.pageID))
    // A tab is a tap already, so its rows are the second.
    for tap in 1...max(1, taps) {
      var next: [Journey] = []
      for journey in here where tap > 1 || journey.pageID == .tonight {
        for id in journey.page(now).map(openers) ?? [] {
          var after = journey
          after.follow(after.tap(.tap(id), now), now)
          if seen.insert(after.pageID).inserted { next.append(after) }
        }
      }
      here = next + (tap == 1 ? here.filter { $0.pageID != .tonight } : [])
    }
    return seen
  }

  /// The pages about sleep were on the Sleep tab by night too.
  @Test func howSleepWorksIsStillThereOnceAppsAreLocked() throws {
    let near = try pages(within: 3, snapshot("page-tonight+2340+locked"))
    #expect(near.contains(PageID("how-sleep-works")))
  }

  /// It's in Settings, under "Locked apps". Tonight's own lock is what Tonight opens, and the page for
  /// every night is changed seldom, so one tap more is fine.
  @Test(arguments: ["0708", "0900", "1300", "1820", "2150"])
  func theNightLockIsThreeTapsAwayAtAnyHour(hour: String) throws {
    let near = try pages(within: 3, snapshot("page-tonight+\(hour)"))
    #expect(near.contains(PageID("night-lock")))
  }

  /// It stands on Tonight while there's room, and always on the Sleep tab: for someone in their first
  /// week, and for someone who has looked through a week's review.
  @Test(arguments: ["0708", "1300", "1820", "2150"], ["", "+nights-shown"])
  func theRunningTestIsTwoTapsAwayAtAnyHour(hour: String, nights: String) throws {
    let near = try pages(within: 2, snapshot("page-tonight+\(hour)+test-on\(nights)"))
    #expect(near.contains(PageID("test-running")))
  }
}
