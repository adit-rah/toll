import Foundation
import Pages
import Promises
import Testing

/// Every change turned on from "Something's changed" is ended from there too, and stays ended.
@MainActor @Suite struct WayBackTests {
  @Test(arguments: [
    ("baby", [PageInput.tap("ok")], Situation.newBaby),
    ("hard-time", [.tap("yes")], .hardTime),
    ("shifts", [.tap("ask")], .shifts),
    ("big", [.choose("kind", "exam"), .tap("next"), .tap("save")], .somethingBig),
  ])
  func whatIsTurnedOnIsEndedFromTheSameRow(
    row: String, turnsItOn: [PageInput], situation: Situation
  ) async {
    let someone = Someone()
    await someone.launch()
    for tap in ["begin", "type", "use", "answered", "choose", "choose", "start"] {
      await someone.tap(tap)
    }
    let lock = someone.status.span

    someone.open(PageID("something-changed"))
    await someone.act(.choose("changed", row))
    for input in turnsItOn { await someone.act(input) }
    #expect(someone.host.snapshot().situation.contains(situation))

    await someone.launch()
    someone.open(PageID("something-changed"))
    await someone.act(.choose("changed", row))
    await someone.tap("back-to-normal")
    #expect(!someone.host.snapshot().situation.contains(situation))
    #expect(someone.status.span == lock)

    await someone.launch()
    #expect(!someone.host.snapshot().situation.contains(situation))
  }
}
