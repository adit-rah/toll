import Promises
import StageRules
import Testing

@testable import SetupPages

/// The first plan as the stage draws it between a touch on a switch and the answer.
struct BetweenTests {
  private func atThePlan() async -> Phone {
    let phone = await Phone()
    phone.sleeps(.init(23, 40), .init(7))
    phone.page = .keepsUp
    await phone.choose("keeps", "losesTrack")
    await phone.choose("keeps", "onlyFreeTime")
    await phone.tap("answered")
    await phone.tap("use-found")
    await phone.chooseApps()
    return phone
  }

  @Test func aSwitchTurnsWhereItStandsAndNothingElseIsDrawn() async {
    let phone = await atThePlan()
    #expect(phone.rows.count == 4)
    for line in phone.rows.map(\.id) {
      for on in [false, true] {
        let (input, before) = (PageInput.toggle(line, on), phone.drawn)
        let steps = Setup.tap(input, on: phone.page, &phone.state, phone.snapshot)
        var between = Between()
        between.tapped(before, input, steps, newest: phone.drawn, token: 1)
        let shown = between.page(phone.drawn)
        #expect(shown != before, "\(input)")
        await phone.carryOut(steps)
        between.answered(1)
        #expect(between.page(phone.drawn) == phone.drawn && shown == phone.drawn, "\(input)")
      }
    }
  }

  /// The plan wouldn't take it: it goes back to how it was, with its time and in its place.
  @Test func aSwitchThatIsRefusedLeavesThePageAsItWas() async {
    let phone = await atThePlan()
    for on in [false, true] {
      for line in phone.rows.map(\.id) {
        let before = phone.rows
        _ = Setup.tap(.toggle(line, on), on: phone.page, &phone.state, phone.snapshot)
        #expect(phone.rows == before, "\(line) \(on)")
      }
      await phone.put(.toggle("reminder", false))
    }
  }

  /// Its time isn't known any more once the app was closed. Its place is.
  @Test func aLineSwitchedOffBeforeTheAppWasClosedKeepsItsPlace() async {
    for line in ["goOutside", "freeTime", "dimLights", "reminder"] {
      let phone = await atThePlan()
      let before = phone.rows.map(\.id)
      await phone.put(.toggle(line, false))
      phone.reopen()
      #expect(phone.page == .firstPlan && phone.rows.map(\.id) == before, "\(line)")
      await phone.put(.toggle(line, true))
      #expect(phone.rows.map(\.id) == before, "\(line)")
    }
  }
}
