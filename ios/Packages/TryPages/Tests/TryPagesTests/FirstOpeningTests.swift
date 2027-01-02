import AllPages
import Foundation
import Pages
import Promises
import StageRules
import Testing

@testable import TryPages

/// The whole way from "Get started" to Tonight, by the taps its pictures are drawn with.
@MainActor @Suite struct FirstOpeningTests {
  @Test(arguments: ["2015", "2350"])
  func itCanBeWalkedOnAPhoneWithNothingOnIt(hour: String) async throws {
    let scenario = try #require(Scenario("page-setup+new+\(hour)"))
    let app = StandInApp(scenario) { Date(timeIntervalSince1970: 1_798_068_000) }
    var journey = try #require(Journey(AllPages.list, at: scenario.page, app.snapshot()))
    var seen = [journey.pageID.rawValue]
    func tap(_ input: PageInput) async {
      var inputs = [input]
      while !inputs.isEmpty {
        let steps = journey.tap(inputs.removeFirst(), app.snapshot())
        for step in steps {
          if let answer = await app.carryOut(step) { inputs.append(answer) }
        }
        journey.follow(steps, app.snapshot())
      }
      if seen.last != journey.pageID.rawValue { seen.append(journey.pageID.rawValue) }
    }
    await tap(.tap("begin"))
    await tap(.choose("keeps", "losesTrack"))
    for id in ["answered", "health", "use-found", "choose", "reminder", "alarm", "offered"] {
      await tap(.tap(id))
    }
    let plan = try #require(journey.page(app.snapshot()))
    let rows = plan.parts.flatMap { if case .rows(let rows) = $0 { rows } else { [Row]() } }
    #expect(rows.first { $0.id == "reminder" }?.detail?.text == "Because you lose track of time")
    #expect(rows.contains { $0.id == "alarm" })
    await tap(.tap("start"))
    if hour == "2350" { await tap(.tap("lock-now")) }
    let steps = [
      "setup", "setup-keeps-up", "setup-when", "setup-found", "setup-apps", "setup-offers",
      "setup-plan",
    ]
    #expect(seen == steps + (hour == "2350" ? ["setup-late", "goodnight"] : ["tonight"]))
  }
}
