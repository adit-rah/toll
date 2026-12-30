import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import SettingsPages

@Suite struct KnownTests {
  /// The evening in the picture.
  static func pictured() -> Snapshot {
    var now = at(18, 20)
    let nights = Source.measured(nights: 22)
    now.facts[.leavesHome] = Fact(TimeOfDay(8, 20), source: .told, asOf: now.now)
    now.facts[.drinksCoffeeLate] = Fact(true, source: .told, asOf: now.now)
    now.facts[.asleep] = Fact(TimeOfDay(23, 40), within: 35, source: nights, asOf: now.now)
    now.facts[.awake] = Fact(TimeOfDay(7), within: 20, source: nights, asOf: now.now)
    // They haven't met the health question, or it would have a row.
    now.facts[.healthAnswer] = Fact(.notAsked, source: .told, asOf: now.now)
    now.sky = SkyPlace(
      city: "New York", latitude: 40.7, longitude: -74, timeZone: "America/New_York",
      snowyWinters: true)
    return now
  }

  static func tap(
    _ input: PageInput, on id: PageID, _ state: inout WorkedOut.State, _ now: Snapshot
  ) -> [PageStep] {
    WorkedOut.tap(input, on: id, &state, now)
  }

  static func opened(_ row: KnownRow) -> WorkedOut.State { .init(row: row) }

  @Test func theListIsThePicture() {
    let page = WorkedOut.page(.workedOut, .init(), Self.pictured())
    #expect(page.title?.text == "What Dusk has worked out")
    #expect(page.lead?.text == "It stays on this iPhone. Tap one to correct it or delete it.")
    #expect(
      page.rowLines == [
        "You leave home / You told Dusk / 8:20 am", "Coffee / You told Dusk / Before 2:50 pm",
        "You fall asleep / Within 35 min, 22 nights / 11:40 pm",
        "You wake up / Within 20 min, 22 nights / 7:00 am",
        "Your sky / From your time zone / New York",
      ])
    #expect(page.others == [PageButton("delete-all", "Delete all of it".phrase, .delete)])
  }

  @Test func timesFromStepsSayTheyAreFromSteps() {
    var now = Self.pictured()
    now.plan = Plan(lines: [], from: .steps(days: 21))
    let rows = WorkedOut.page(.workedOut, .init(), now).rowLines
    #expect(rows.contains("You fall asleep / From when your steps stop and start / 11:40 pm"))
    #expect(rows.contains("You wake up / From when your steps stop and start / 7:00 am"))
    #expect(rows.contains("Coffee / You told Dusk / After lunch"))
  }

  @Test func freeDaysAreAsInThePictureAfterThreeMonths() {
    var now = Self.pictured()
    now.facts[.asleepWeekend] = Fact(
      TimeOfDay(0, 40), source: .measured(nights: 90), asOf: now.now)
    now.facts[.weekendLaterMinutes] = Fact(60, source: .measured(nights: 90), asOf: now.now)
    let rows = WorkedOut.page(.workedOut, .init(), now).rowLines
    #expect(rows.contains("On free days / Asleep at 12:40 am / 1 h later"))
  }

  @Test func oneDeletedLineCanBeBroughtBack() {
    let now = Self.pictured()
    var state = Self.opened(.leaves)
    #expect(
      Self.tap(.tap("delete"), on: .known, &state, now).asked
        == [.forget(fact: "leaves.weekday"), .forget(fact: "leaves.changes")])
    var after = now
    after.facts.delete("leaves.weekday")
    let page = WorkedOut.page(.workedOut, state, after)
    guard case .undo(let id, _, let until) = page.parts.first else {
      Issue.record("no way back")
      return
    }
    #expect(id == "undo" && until == now.now + 10)
    #expect(
      Self.tap(.tap("undo"), on: .workedOut, &state, after).asked
        == [.set(fact: "leaves.weekday", .time(TimeOfDay(8, 20)))])
    #expect(state.undo == nil)
    // It runs out.
    _ = Self.tap(.tap("delete"), on: .known, &state, now)
    after.now += 11
    if case .undo = WorkedOut.page(.workedOut, state, after).parts.first {
      Issue.record("still offered")
    }
  }

  /// The plan unlearns all of it at once, so its page says that first and offers no way back.
  @Test func whatCameFromTheirNightsSaysWhatGoesWithIt() {
    let now = Self.pictured()
    for row in KnownRow.all where row.isFromNights {
      var state = Self.opened(row)
      #expect(
        row.delete(now) == [.send(.plan(.forget(fact: "asleep.weeknight")))], "\(row)")
      guard row.thing(now) != nil else { continue }
      #expect(
        WorkedOut.page(.known, state, now).texts.contains(KnownWords().goesTogether.text))
      _ = Self.tap(.tap("delete"), on: .known, &state, now)
      #expect(state.undo == nil)
    }
  }

  @Test func answersAreCorrectedWhereTheyreShown() {
    var now = Self.pictured()
    var state = Self.opened(.coffee)
    #expect(
      WorkedOut.page(.known, state, now).choices.map(\.name.text) == [
        "A small cup after lunch", "More than that after lunch", "Only in the morning", "No",
      ])
    #expect(
      Self.tap(.choose("coffee", "morning"), on: .known, &state, now)
        == [.send(.plan(.told(question: "coffee", answers: ["morning"]))), .back])

    state = Self.opened(.leaves)
    #expect(Self.tap(.time("time", TimeOfDay(8)), on: .known, &state, now) == [])
    #expect(
      Self.tap(.tap("save"), on: .known, &state, now).asked
        == [.set(fact: "leaves.weekday", .time(TimeOfDay(8)))])

    now.tell([.lieAwake: ["yes"], .bedTime: ["1410"]])
    state = Self.opened(.answer(.lieAwake))
    #expect(
      Self.tap(.choose("yes", "no"), on: .known, &state, now)
        == [.send(.plan(.told(question: "lieAwake", answers: ["no"]))), .back])
    #expect(
      WorkedOut.page(.workedOut, .init(), now).rowLines
        .contains("You get into bed / You told Dusk / 11:30 pm"))
  }

  /// Said to the plan, nothing would count as "as far as it goes", and the rest it would pass over.
  @Test func anAnswerAskedForOnceIsForgottenWhereItsKept() {
    for question in PlanQuestion.allCases where question.isAskedOnce {
      let steps = KnownRow.answer(question).delete(at(18, 20))
      #expect(steps.first == own(.forget(fact: "told.\(question.rawValue)")).first)
      #expect(!steps.contains(.send(.plan(.told(question: question.rawValue, answers: [])))))
    }
  }

  @Test func afterAYesNobodyIsToldTestsComeBackOrThatOneRuns() {
    var now = Self.pictured()
    now.situation = [.away, .healthCaution]
    now.own[.back] = Night(year: 2027, month: 1, day: 3)
    now.facts[.testRunning] = Fact(true, source: .told, asOf: now.now)
    let away = Changes.page(.away, .init(), now).lead?.text.plain
    #expect(away?.hasPrefix("Suggestions start again on Sunday, January 3.") == true)
    #expect(KnownRow.test.thing(now) == nil)
  }

  /// The plan keeps nothing of it, so the question comes again before anything a clear no allows.
  @Test func deletingTheHealthAnswerLeavesItNotAsked() {
    #expect(
      KnownRow.health.delete(at(18, 20)) == [
        .send(.plan(.told(question: "health", answers: []))),
        .send(.plan(.forget(fact: "health.answer"))),
      ])
    #expect(!HealthAnswer.notAsked.mayOfferEarlierNapOrTest)
    // It never says on the list which of them it was.
    var now = at(18, 20)
    now.situation.insert(.healthCaution)
    #expect(
      WorkedOut.page(.workedOut, .init(), now).rowLines
        .contains("Health check / You told Dusk / Answered"))
  }

  @Test func theSkyCanBeCorrectedAndGoesBackToTheTimeZone() {
    var now = Self.pictured()
    #expect(WorkedOut.page(.known, Self.opened(.sky), now).buttons == ["Use where I am"])
    now.own[.skies] = [now.sky, .toronto]
    var state = Self.opened(.sky)
    #expect(WorkedOut.page(.known, state, now).choices.map(\.id) == ["Toronto"])
    let steps = Self.tap(.choose("sky", "Toronto"), on: .known, &state, now)
    guard case .send(.window(.setSky(let sky))) = steps.first else {
      Issue.record("not sent")
      return
    }
    #expect(sky.corrected && sky.city == "Toronto")
    now.sky = sky
    #expect(
      WorkedOut.page(.workedOut, .init(), now).rowLines
        .contains("Your sky / You told Dusk / Toronto"))
    #expect(WorkedOut.page(.known, Self.opened(.sky), now).buttons == ["Use where I am", "Delete"])
  }

  @Test func atNightNoRowHasATimeToWorkOut() {
    var now = Self.pictured()
    now.lock = locked().lock
    let rows = WorkedOut.page(.workedOut, .init(), now).rowLines
    #expect(rows.first == "You leave home / You told Dusk")
    #expect(rows.contains("You wake up / Within 20 min, 22 nights / 7:00 am"))
  }
}
