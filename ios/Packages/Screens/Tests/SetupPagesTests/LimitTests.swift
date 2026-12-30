import Foundation
import Pages
import Promises
import Testing

@testable import SetupPages

/// A step that can't be taken is shown as one, with the reason, and any other step moves the time.
@Suite struct LimitTests {
  private static func steppers(_ page: Page) -> [Stepper] {
    page.parts.flatMap { part -> [Stepper] in
      if case .steppers(let some) = part { some } else { [] }
    }
  }

  @Test(arguments: [PageID.typeTimes, .weekendTimes, .intoBed, .lockTimes, .lockDay])
  func everyStepDoesWhatItShows(_ page: PageID) async {
    let phone = await Phone()
    // Only they have a page for each evening.
    if page == .lockDay {
      var kept = SetupKept()
      kept.keepsUp = [.scheduleChanges]
      phone.own[.setup] = kept
    }
    phone.page = page
    phone.state = Setup.start(page, phone.snapshot)
    let ids = Self.steppers(phone.drawn).map(\.id)
    #expect(!ids.isEmpty)
    for id in ids {
      for by in [-1, 1] {
        phone.state = Setup.start(page, phone.snapshot)
        var taken = 0
        while taken < 288, let shown = Self.steppers(phone.drawn).first(where: { $0.id == id }) {
          let can = by < 0 ? shown.canLess : shown.canMore
          let before = shown.value
          await phone.put(.step(id, by))
          let after = Self.steppers(phone.drawn).first { $0.id == id }?.value
          #expect((after != before) == can, "\(id) at \(before.text)")
          #expect((shown.why == nil) == (shown.canLess && shown.canMore), "\(id)")
          guard can else {
            #expect(
              shown.why?.voice
                == (by < 0 ? "That’s as early as it goes." : "That’s as late as it goes."))
            break
          }
          taken += 1
        }
        #expect(taken > 0 && taken < 288, "\(id), \(by)")
      }
    }
  }

  /// Times read from their nights can't be changed on that page, so it gives no reason either.
  @Test func timesThatOnlyShowHaveNoLimit() async {
    let phone = await Phone()
    phone.sleeps(.init(21), .init(10))
    phone.page = .foundTimes
    #expect(Self.steppers(phone.drawn).allSatisfy { !$0.steps && $0.why == nil })
  }

  @Test func theTwoTimesStandOneAboveTheOther() async {
    let phone = await Phone()
    phone.page = .typeTimes
    let widths = phone.drawn.parts.compactMap { part in
      if case .steppers(let some) = part { some.count } else { nil }
    }
    #expect(widths == [1, 1])
  }
}
