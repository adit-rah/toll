import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import PlanPages

/// "I'm outside" on the page of the line about it.
@Suite struct OutsideTests {
  private func at(_ hour: Int, _ minute: Int, state: LockState? = nil) -> Snapshot {
    .standIn(People.losesTrack, at: TimeOfDay(hour, minute), state: state)
  }

  private func tapped(_ now: Snapshot) -> [PageStep] {
    var state = YourPlan.State()
    return YourPlan.tap(.tap("outside"), on: .why(.goOutside), &state, now)
  }

  private func page(_ now: Snapshot) -> Page { YourPlan.page(.why(.goOutside), .init(), now) }

  @Test func itIsHeardAndGoesBackToWhereTheLineWas() {
    let now = at(7, 8)
    #expect(page(now).main == PageButton("outside", Phrase("I’m outside"), .main))
    #expect(page(now).others.map(\.id) == ["take-out", "change"])
    #expect(tapped(now) == [.send(.evening(.iWentOutside)), .back])
  }

  @Test func onceSaidOrOverThePageIsAsItWas() {
    var been = at(7, 8)
    been.facts[.beenOutside] = Fact(true, source: .told, asOf: been.now)
    var inside = at(7, 8)
    inside.facts[.opensCurtains] = Fact(true, source: .told, asOf: inside.now)
    for now in [been, inside, at(7, 41), at(18, 20), at(1, 0, state: .due)] {
      #expect(page(now).main == nil && tapped(now) == [])
    }
  }

  @Test func noOtherLineHasIt() {
    for kind in PlanLineKind.allCases where kind != .goOutside {
      #expect(YourPlan.page(.why(kind), .init(), at(7, 8)).main?.id != "outside")
    }
  }
}
