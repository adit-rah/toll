import Pages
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
    await phone.chooseApps(turningOn: [.reminder])
    return phone
  }

  /// Past midnight the weeknights' sentence became the weekend's, and flew over the page to it.
  @Test func eachHalfOfTheWeekKeepsItsSentenceAsTheTimeGoesPastMidnight() async {
    let phone = await Phone()
    phone.state.kept.answered = true
    phone.state.draft = .init(
      week: .init(asleep: .init(23), awake: .init(7)),
      weekend: .init(asleep: .init(23, 55), awake: .init(8)))
    phone.page = .weekendTimes
    var seen: Set<String> = []
    for _ in 0..<24 {
      let before = phone.drawn
      _ = Setup.tap(.step("asleep", 1), on: phone.page, &phone.state, phone.snapshot)
      _ = Setup.tap(.step("weekend-asleep", 1), on: phone.page, &phone.state, phone.snapshot)
      #expect(!Movement.rearranges(before, phone.drawn), "\(phone.drawn.says)")
      seen.formUnion(phone.drawn.says)
    }
    #expect(seen.contains { $0.contains("lock at midnight") })
  }

  /// Setup keeps every answer, and the page once waited for that: the time changed alone, and all that
  /// follows from it came after, fading, ten times a second.
  @Test func aNumberBringsItsWholePageWithItAndDoesntWaitForItsSaving() async {
    let phone = await Phone()
    phone.state.kept.answered = true
    phone.state.draft = .init(
      week: .init(asleep: .init(23), awake: .init(7)),
      weekend: .init(asleep: .init(23, 55), awake: .init(8)))
    phone.page = .weekendTimes
    var limits = 0
    func whys(_ page: Page) -> Int {
      page.parts.reduce(0) { count, part in
        guard case .steppers(let steppers) = part else { return count }
        return count + steppers.filter { $0.why != nil }.count
      }
    }
    for _ in 0..<70 {
      let (before, input) = (phone.drawn, PageInput.step("asleep", 1))
      let steps = Setup.tap(input, on: phone.page, &phone.state, phone.snapshot)
      var between = Between()
      let shown = between.tapped(before, input, steps, newest: phone.drawn, token: 1)
      #expect(shown == phone.drawn)
      // At the limit a line comes in, and what's under it is seen to make room.
      let comes = whys(before) != whys(phone.drawn)
      #expect(input.isSeenMoving(steps, from: before, to: shown, held: true) == comes)
      if comes { limits += 1 }
    }
    #expect(limits == 1)
  }

  @Test func aSwitchTurnsWhereItStandsAndNothingElseIsDrawn() async {
    let phone = await atThePlan()
    #expect(phone.rows.count == 4)
    for line in phone.rows.map(\.id) {
      for on in [false, true] {
        let (input, before) = (PageInput.toggle(line, on), phone.drawn)
        let steps = Setup.tap(input, on: phone.page, &phone.state, phone.snapshot)
        var between = Between()
        let shown = between.tapped(before, input, steps, newest: phone.drawn, token: 1)
        #expect(shown != before, "\(input)")
        await phone.carryOut(steps)
        #expect(shown == phone.drawn, "\(input)")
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
