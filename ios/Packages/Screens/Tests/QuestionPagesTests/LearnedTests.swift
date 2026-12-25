import Foundation
import Promises
import Testing

@testable import QuestionPages

private let locks = LockCommand.choose(AppChoice(data: nil, count: 5))

private func known(_ phone: Phone) -> Snapshot {
  var now = phone.snapshot
  now.facts[.leaveOpen] = Fact(
    LeaveOpenAsk(times: 4, weeks: 2, yes: locks), source: .told, asOf: phone.now)
  now.facts[.fewerNights] = Fact(
    FewerNightsAsk(weeks: 8, late: [5, 1], yes: locks), source: .told, asOf: phone.now)
  return now
}

private func plain(_ phrase: Phrase?) -> String? {
  phrase?.text.replacingOccurrences(of: "\u{a0}", with: " ")
}

@Suite struct LearnedTests {
  @Test func theyReadAsDrawn() async {
    let phone = await Phone(.askLeaveOpen)
    let now = known(phone)
    let open = Questions.page(.askLeaveOpen, Questions.start(.askLeaveOpen, now), now)
    #expect(open.title?.text == "Leave this app open at night?")
    #expect(plain(open.lead) == "You unlocked your apps from it 4 times in 2 weeks.")
    #expect(open.main?.label.text == "Leave it open")
    #expect(open.others.map(\.label.text) == ["Keep it locked", "Not now"])

    let nights = Questions.page(.askFewerNights, Questions.start(.askFewerNights, now), now)
    #expect(nights.title?.text == "Lock only on the nights you need it?")
    #expect(
      plain(nights.lead)
        == "You’ve kept your plan for 8 weeks. Before that, Sundays and Thursdays ran late.")
    #expect(nights.main?.label.text == "Sundays and Thursdays")
    #expect(nights.others.map(\.label.text) == ["Keep every night", "Not now"])
  }

  @Test(arguments: [PageID.askLeaveOpen, .askFewerNights])
  func yesSendsTheChangeThatCameWithTheQuestion(_ page: PageID) async {
    let phone = await Phone(page)
    let now = known(phone)
    var state = Questions.start(page, now)
    #expect(
      Questions.tap(.tap("yes"), on: page, &state, now)
        == [.send(.lock(locks)), .send(.answer(message: page.rawValue, .yes)), .close])
    #expect(
      Questions.tap(.tap("keep"), on: page, &state, now)
        == [.send(.answer(message: page.rawValue, .no)), .close])
    #expect(
      Questions.tap(.tap("not-now"), on: page, &state, now)
        == [.send(.answer(message: page.rawValue, .notNow)), .close])
  }

  @Test func nothingIsAskedUntilSomethingIsKnown() async {
    for page in [PageID.askLeaveOpen, .askFewerNights] {
      let drawn = await Phone(page).drawn
      #expect(drawn.main == nil && drawn.others.isEmpty)
    }
  }

  @Test func someoneCarefulIsNotAskedAboutFewerNights() async {
    let phone = await Phone(.askFewerNights, health: "yes")
    let now = known(phone)
    #expect(Questions.page(.askFewerNights, Questions.start(.askFewerNights, now), now).main == nil)
  }
}
