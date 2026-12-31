import Foundation
import Pages
import Promises
import Testing

@testable import QuestionPages

private let setupQuestions: [(PageID, PlanQuestion, [String])] = [
  (.askCoffee, .coffee, ["smallAfterLunch", "moreAfterLunch", "morning", "no"]),
  (.askWakes, .wakes, ["alarm", "other"]),
  (.askOutside, .outside, ["yes", "no"]),
]

private func choices(_ page: Page) -> [String] {
  page.parts.flatMap { part -> [String] in
    if case .choices(_, let some, _, _) = part { some.map(\.id) } else { [] }
  }
}

@Suite struct AnswerTests {
  @Test func everyAnswerReachesThePlanAndIsNotAskedAgain() async {
    for (page, question, answers) in setupQuestions {
      let drawn = await Phone(page).drawn
      #expect(choices(drawn) == answers)
      for answer in answers {
        let phone = await Phone(page)
        #expect(phone.planner.questions(at: phone.now).contains(question))
        await phone.put(.choose("answer", answer))
        #expect(
          !phone.planner.questions(at: phone.now).contains(question), "\(page.rawValue) \(answer)")
        for day in 2...60 {
          phone.at(day, 13)
          #expect(phone.asked != page.rawValue, "\(page.rawValue) \(answer), day \(day)")
        }
      }
    }
  }

  @Test func theAnswersThatAddOrRenameALineDo() async {
    let coffee = await Phone(.askCoffee)
    await coffee.put(.choose("answer", "moreAfterLunch"))
    #expect(coffee.planner.plan(at: coffee.now)?.line(.lastCoffee)?.time == TimeOfDay(14, 50))

    let alarm = await Phone(.askWakes)
    await alarm.put(.choose("answer", "alarm"))
    #expect(alarm.planner.plan(at: alarm.now)?.line(.alarm) != nil)

    let inside = await Phone(.askOutside)
    #expect(!inside.planner.opensCurtains())
    await inside.put(.choose("answer", "no"))
    #expect(inside.planner.opensCurtains())
  }

  @Test func notNowIsAlwaysThereAndTellsThePlanNothing() async {
    for (page, question, _) in setupQuestions {
      let phone = await Phone(page)
      #expect(phone.drawn.others.map(\.label.text) == ["Not now"])
      await phone.put(.tap("not-now"))
      #expect(phone.sent == [.answer(message: page.rawValue, .notNow)])
      #expect(phone.planner.questions(at: phone.now).contains(question))
    }
  }

  @Test func afterThreeNotNowsNothingIsAskedForAMonth() async {
    let phone = await Phone(.askCoffee)
    for day in 1...3 {
      phone.at(day, 13)
      await phone.put(.tap("not-now"))
    }
    for day in 4...32 {
      phone.at(day, 13)
      #expect(phone.asked == nil, "day \(day)")
    }
  }

  /// Each question is asked because an answer to it changes the plan. These are the answers that
  /// leave it as it is, held here so a change in the plan's rules is seen.
  @Test func answersThatMoveThePlan() async {
    var same: [String] = []
    for (page, _, answers) in setupQuestions {
      for answer in answers {
        let phone = await Phone(page)
        let before = (phone.planner.plan(at: phone.now), phone.planner.opensCurtains())
        await phone.put(.choose("answer", answer))
        let after = (phone.planner.plan(at: phone.now), phone.planner.opensCurtains())
        if before == after { same.append("\(page.rawValue) \(answer)") }
      }
    }
    #expect(
      same == [
        "ask-coffee smallAfterLunch", "ask-coffee morning", "ask-coffee no", "ask-wakes other",
        "ask-outside yes",
      ])
  }

  @Test func nothingIsAskedAfterTheLock() async {
    for page in Questions.pages {
      let phone = await Phone(page)
      phone.at(1, 2)
      var now = phone.snapshot
      now.lock = LockStatus(
        .locked(Locked(since: phone.now.addingTimeInterval(-600))), span: now.lock.span, apps: 6,
        unlocksLeft: 3, version: 1)
      let drawn = Questions.page(page, Questions.start(page, now), now)
      #expect(choices(drawn) == [], "\(page.rawValue)")
      #expect(drawn.main == nil && drawn.others.isEmpty && drawn.parts.isEmpty, "\(page.rawValue)")
      var state = Questions.start(page, now)
      for tap: PageInput in [
        .choose("answer", "no"), .tap("not-now"), .tap("accept"), .tap("keep"), .tap("monthly"),
        .tap("save"), .tap("differs"),
      ] {
        #expect(Questions.tap(tap, on: page, &state, now) == [])
      }
    }
  }

  /// A question whose answer the plan couldn't use isn't asked.
  @Test func nothingIsAskedWhereTheAnswerWouldChangeNothing() async {
    for (page, _, _) in setupQuestions {
      let lockOnly = await Phone(page)
      _ = await lockOnly.planner.send(.set(.justTheLock, true), at: lockOnly.now)
      #expect(choices(lockOnly.drawn) == [], "\(page.rawValue)")
    }
    let removed = await Phone(.askCoffee)
    _ = await removed.planner.send(.remove(.lastCoffee), at: removed.now)
    #expect(choices(removed.drawn) == [])
  }

  @Test func theTwoQuestionsAboutHowItsGoing() async {
    let unasked = await Phone(.askAsFar)
    #expect(unasked.drawn.main == nil)
    let far = await Phone(.askAsFar)
    far.asking = [.asFarAsItGoes]
    #expect(far.drawn.title?.text == "Your lock is 90\u{a0}minutes earlier now.")
    #expect(far.drawn.main?.label.text == "Choose a wake-up time")
    #expect(
      far.drawn.others.map(\.label.text) == ["Keep it as it is"])
    await far.put(.tap("keep"))
    #expect(far.sent == [.plan(.told(question: "asFarAsItGoes", answers: ["keep"]))])

    for (tap, answer) in [
      ("monthly", "monthly"), ("sundays", "weekly"), ("not-really", "notReally"),
    ] {
      let kept = await Phone(.askKept)
      kept.asking = [.keptEightWeeks]
      #expect(kept.drawn.title?.text.hasPrefix("You’ve kept your plan") == true)
      await kept.put(.tap(tap))
      #expect(kept.sent == [.plan(.told(question: "keptEightWeeks", answers: [answer]))])
    }
  }

  @Test(arguments: ["yes", "skip", "unsure"])
  func someoneCarefulIsOfferedNoChangeOfTimes(_ health: String) async {
    for page in [PageID.askAsFar, .askKept, .offer] {
      let phone = await Phone(page, health: health)
      var now = phone.snapshot
      let offer = PlanOffer(
        id: UUID(), change: .goBack(lock: TimeOfDay(23, 30)), ends: phone.now + 3600)
      now.offer = offer
      now.facts[.offerSaid] = Fact(
        OfferSaid(
          offer.id,
          OfferWords(title: Phrase("a"), detail: nil, accept: Phrase("b"), keep: Phrase("c"))),
        source: .told, asOf: phone.now)
      let drawn = Questions.page(page, Questions.start(page, now), now)
      #expect(drawn.main == nil && drawn.others.isEmpty, "\(page.rawValue)")
      var state = Questions.start(page, now)
      let steps = Questions.tap(.tap("accept"), on: page, &state, now)
      #expect(!steps.contains { if case .send = $0 { true } else { false } }, "\(page.rawValue)")
    }
  }

  @Test func theOfferIsWordedByThePlanAndAnswered() async {
    let phone = await Phone(.offer)
    var now = phone.snapshot
    let offer = PlanOffer(
      id: UUID(), change: .lockLater(TimeOfDay(23, 30)), ends: phone.now + 3600)
    now.offer = offer
    #expect(Questions.page(.offer, Questions.start(.offer, now), now).main == nil)
    let words = OfferWords(
      title: Phrase("Move your lock to 11:30 pm?"), detail: Phrase("Why"),
      accept: Phrase("Move it to 11:30 pm"), keep: Phrase("Keep 11:10 pm"))
    now.facts[.offerSaid] = Fact(OfferSaid(offer.id, words), source: .told, asOf: phone.now)
    let drawn = Questions.page(.offer, Questions.start(.offer, now), now)
    #expect(drawn.title == words.title)
    #expect(drawn.lead == words.detail)
    #expect(drawn.main?.label == words.accept)
    #expect(drawn.others.map(\.label.text) == ["Keep 11:10 pm"])
    var state = Questions.start(.offer, now)
    #expect(
      Questions.tap(.tap("keep"), on: .offer, &state, now)
        == [.send(.plan(.answer(offer.id, yes: false))), .close])
  }

  @Test func whenTheyLeaveHomeIsPickedAndKept() async {
    let phone = await Phone(.askLeaving)
    #expect(phone.drawn.title?.text == "When do you usually leave home?")
    await phone.put(.tap("weekdays"))
    #expect(phone.page == .leavingWeekdays)
    await phone.put(.time("time", TimeOfDay(8, 20)))
    await phone.put(.tap("done"))
    #expect(rows(phone.drawn) == ["Weekdays 8:20\u{a0}am", "Weekends No usual time"])
    await phone.put(.tap("weekends"))
    await phone.put(.tap("none"))
    await phone.put(.tap("save"))
    #expect(phone.own[.leaving]?.weekday == TimeOfDay(8, 20))
    #expect(phone.sent.last == .answer(message: "ask-leaving", .yes))
    await phone.put(.tap("differs"))
    #expect(phone.own[.leaving]?.differsEveryDay == true)
    #expect(phone.own[.leaving]?.weekday == nil)
  }

  private func rows(_ page: Page) -> [String] {
    page.parts.flatMap { part -> [String] in
      guard case .rows(let rows) = part else { return [] }
      return rows.map { row in
        if case .opens(let value) = row.end { "\(row.name.text) \(value?.text ?? "")" } else { "" }
      }
    }
  }
}

@Suite struct SaidNoTests {
  /// Where a drawn button is already the no, or the close mark is the way out, nothing is added.
  @Test(arguments: [PageID.askAsFar, .askKept])
  func noExtraNotNow(_ page: PageID) async {
    let phone = await Phone(page)
    var now = phone.snapshot
    now.facts[.planAsks] = Fact([.asFarAsItGoes, .keptEightWeeks], source: .told, asOf: now.now)
    let drawn = Questions.page(page, Questions.start(page, now), now)
    // Three equal answers about keeping it up, so none of them is white.
    #expect(drawn.wayOut == .close && (drawn.main != nil || page == .askKept))
    #expect(drawn.parts.isEmpty)
    #expect(!drawn.others.contains { $0.label.text == "Not now" })
  }

  /// A tap that says no always sends it. These are the pages with a "Not now".
  @Test(arguments: [PageID.askCoffee, .askWakes, .askOutside, .askLeaving])
  func everyNoIsSent(_ page: PageID) async {
    let phone = await Phone(page)
    var state = Questions.start(page, phone.snapshot)
    let steps = Questions.tap(.tap("not-now"), on: page, &state, phone.snapshot)
    #expect(steps == [.send(.answer(message: page.rawValue, .notNow)), .close], "\(page.rawValue)")
  }
}
