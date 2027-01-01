import AllPages
import Foundation
import Pages
import Promises
import StageRules
import Testing

@testable import TryPages

private let repo = (0..<6).reduce(URL(filePath: #filePath)) { url, _ in
  url.deletingLastPathComponent()
}

/// What `ios/scripts/render.sh` draws as `one-look`: a line that names no scenario or no page would be
/// drawn as a sentence saying so.
@MainActor @Suite struct OneLookTests {
  private func lines() throws -> [String] {
    try String(contentsOf: repo.appending(path: "ios/scripts/one-look.txt"), encoding: .utf8)
      .split(separator: "\n").filter { !$0.hasPrefix("#") }.map {
        $0.replacingOccurrences(of: "big ", with: "").replacingOccurrences(of: "view ", with: "")
      }
  }

  @Test func everyLineOpensAPage() throws {
    for line in try lines() {
      let name = String(line.prefix { $0 != ":" })
      // Widgets are drawn by their own scene.
      if name.hasPrefix("new-widget-") { continue }
      let scenario = try #require(Scenario(String(name.dropFirst(4))), "\(line)")
      let app = StandInApp(scenario) { Date(timeIntervalSince1970: 1_798_068_000) }
      let journey = Journey(AllPages.list, at: scenario.page, app.snapshot())
      #expect(journey?.page(app.snapshot()) != nil, "\(line)")
    }
  }

  @Test func theMomentIsTheOneAskedFor() throws {
    func snapshot(_ name: String) throws -> Snapshot {
      let scenario = try #require(Scenario(name), "\(name)")
      return StandInApp(scenario) { Date(timeIntervalSince1970: 1_798_068_000) }.snapshot()
    }
    let evening = try snapshot("page-friends+named+2015")
    #expect(evening.friends.map(\.name) == ["Sam", "Noor", "Leo", "Maya"])
    #expect(
      evening.friends.compactMap { evening.friendsNow.windows[$0.id]?.hour }
        == [.evening, .night, .evening, .day])
    let lock = try #require(evening.lock.span?.lock)
    #expect(lock.timeIntervalSince(evening.now) == 175 * 60)
    #expect(try snapshot("page-unlock+2340+locked+one-used").lock.unlocksLeft == 2)
    #expect(try snapshot("page-tonight+on-0105").night == Night(year: 2027, month: 1, day: 5))
    #expect(try snapshot("page-tonight+window-sea").window == .openSea)
    #expect(evening.friendsNow.notes[evening.friends[1].id] == .goodnight)
    let morning = try snapshot("page-tonight+0708+slept")
    #expect(morning.nights.compactMap(\.planned).contains { $0.unlock == morning.now - 8 * 60 })
    let weekends = try snapshot("page-night-lock+later-weekends").usual?.byWeekday
    #expect(weekends?[6]?.lock == TimeOfDay(0, 10))
    #expect(try snapshot("page-why-lastCoffee+measured-22").plan?.from == .sleep(nights: 22))
    #expect(try !snapshot("page-tonight").sky.snowyWinters)
    #expect(try snapshot("page-tonight+snowy").sky.snowyWinters)
    #expect(try snapshot("page-setup-lock-times+asleep-2330").usual != nil)
    #expect(Scenario("page-tonight+window-moon") == nil)
    #expect(Scenario("page-tonight+on-0230") == nil)
  }
}
