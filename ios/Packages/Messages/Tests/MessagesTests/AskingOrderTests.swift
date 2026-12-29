import Alarm
import Foundation
import Promises
import StandIns
import Testing

@testable import Messages

/// Someone who has been asked nothing and could be asked everything.
private let person = People.typedTimes
private let calendar = person.calendar
private let first = Night(year: 2026, month: 3, day: 2)

private func messenger(_ history: History) -> Messenger {
  Messenger(
    appName: name, health: { .clear }, history: history, calendar: { calendar })
}

private func started() -> History {
  var history = History()
  history.started = first
  return history
}

private func morning(_ day: Night, early: Bool = false) -> Snapshot {
  var snapshot = phone(
    person, at: day.date(at: .init(12, 30), in: calendar) ?? .distantPast)
  snapshot.facts[.drinksCoffeeLate] = nil
  snapshot.facts[.leavesHome] = nil
  snapshot.plan = Plan(lines: [], from: .typed)
  if early {
    // An alarm for tomorrow alone, long before apps unlock.
    snapshot.own[.alarm] = AlarmChoices(once: .init(day, .init(5)))
  }
  return snapshot
}

private func asks(_ snapshot: Snapshot, _ history: History = started()) -> String? {
  messenger(history).question(for: snapshot)?.message.id
}

struct AskingOrderTests {
  /// Ill or fasting, they've been told that nothing is asked.
  @Test(arguments: [Situation.ill, .ramadan, .newBaby, .hardTime])
  func fridayEveningAsksNothingOfSomeoneWhoWasPromisedQuiet(_ why: Situation) {
    let friday = first.adding(4, in: calendar)
    var now = phone(
      person, at: friday.date(at: .init(18, 30), in: calendar) ?? .distantPast)
    #expect(asks(now) == "ask-saturday")
    now.situation = why
    #expect(asks(now) == nil)
  }

  @Test func nothingNewIsAskedDuringRamadan() {
    let today = AskingOrder.Today(
      day: first.adding(20, in: calendar), calendar: calendar, isNight: false,
      situation: .ramadan, nightsLocked: 20)
    for id in AskingOrder.all { #expect(!AskingOrder.allows(id, [:], today)) }
  }

  @Test func sixtyDaysOfEverythingAskable() {
    let messages = messenger(started())
    var asked: [(day: Int, id: String)] = []
    for day in 0..<60 {
      let night = first.adding(day, in: calendar)
      let now = morning(night, early: day % 3 == 0)
      let id = messages.question(for: now)?.message.id
      if let id { messages.shown(id, at: now.now) }
      if let id, AskingOrder.all.contains(id) { asked.append((day, id)) }
    }
    #expect(asked.count >= 4)
    #expect(asked.first.map { $0.day >= 3 } == true)
    for (one, next) in zip(asked, asked.dropFirst()) {
      #expect(next.day - one.day >= 7)
      if AskingOrder.permissions.contains(one.id), AskingOrder.permissions.contains(next.id) {
        #expect(next.day - one.day >= 14)
      }
    }
    // Ignored twice, then sixty days.
    for id in AskingOrder.all {
      let days = asked.filter { $0.id == id }.map(\.day)
      if days.count > 2 { #expect(days[2] - days[1] >= 60) }
    }
  }

  @Test func aNoHoldsForSixtyDaysAndItComesOnceMore() {
    let no = first.adding(5, in: calendar)
    func today(_ days: Int) -> AskingOrder.Today {
      .init(
        day: no.adding(days, in: calendar), calendar: calendar, isNight: false, situation: [],
        nightsLocked: 20)
    }
    var history = History()
    history.noteAsked("ask-coffee", on: no)
    history.noteNo("ask-coffee", on: no)
    #expect(!AskingOrder.allows("ask-coffee", history.asked, today(59)))
    #expect(AskingOrder.allows("ask-coffee", history.asked, today(60)))
    history.noteAsked("ask-coffee", on: no.adding(60, in: calendar))
    #expect(!AskingOrder.allows("ask-coffee", history.asked, today(200)))
  }

  @Test func pickedIsNotAskedUntilItIsOnThePage() {
    let messages = messenger(started())
    let now = morning(first.adding(5, in: calendar))
    let id = messages.question(for: now)?.message.id
    #expect(id.map(AskingOrder.all.contains) == true)
    #expect(messages.history.asked.isEmpty)
    if let id { messages.shown(id, at: now.now) }
    #expect(messages.history.asked.count == 1)
  }

  @Test func aNoFromThePageIsNotCrossedOffForGood() async {
    let messages = messenger(started())
    let now = morning(first.adding(5, in: calendar))
    await messages.answered("ask-coffee", .notNow, at: now.now)
    #expect(messages.history.asked["ask-coffee"]?.no != nil)
    #expect(!messages.history.answeredQuestions.contains("ask-coffee"))
  }

  @Test func notInTheFirstNightsAtNightAfterABadOneOrWhenQuiet() {
    let day = first.adding(10, in: calendar)
    #expect(asks(morning(day)).map(AskingOrder.all.contains) == true)
    for early in 0..<3 {
      #expect(asks(morning(first.adding(early, in: calendar))) == nil)
    }
    var night = morning(day)
    night.now = day.date(at: .init(23, 30), in: calendar) ?? .distantPast
    #expect(asks(night) == nil)

    struct Said: Codable, Sendable, Equatable { var night: Night }
    var bad = morning(day)
    bad.own[OwnKey<Said>("bad-night")] = Said(night: day.adding(-1, in: calendar))
    #expect(asks(bad) == nil)

    for quiet in [Situation.hardTime, .ill, .newBaby] {
      var snapshot = morning(day, early: true)
      snapshot.situation = quiet
      #expect(asks(snapshot).map(AskingOrder.all.contains) != true)
    }
  }

  @Test func theCalendarComesFirstTheDayBeforeAnEarlyStart() {
    let day = first.adding(10, in: calendar)
    #expect(asks(morning(day, early: true)) == "ask-calendar")
    #expect(asks(morning(day)) == "ask-apple-health")
  }

  /// Someone who allowed sleep before the app read steps.
  @Test func stepsAreAskedForWhenSleepIsAlreadyThere() {
    var snapshot = morning(first.adding(10, in: calendar))
    snapshot.plan = Plan(lines: [], from: .sleep(nights: 28))
    #expect(asks(snapshot) != "ask-apple-health")
    snapshot.facts[.healthHasMore] = Fact(true, source: .told, asOf: snapshot.now)
    let asked = messenger(started()).question(for: snapshot)?.message
    #expect(asked?.id == "ask-apple-health")
    #expect(asked?.title.text == "Use your steps too?")
  }

  @Test func safetySundayAndLastNightDoNotPassThroughIt() {
    var history = History()
    history.noteAsked("ask-coffee", on: first)
    let today = AskingOrder.Today(
      day: first, calendar: calendar, isNight: true, situation: .hardTime, nightsLocked: 0)
    for id in ["ask-health", "review-line", "how-slept", "offer-early-start", "ask-saturday"] {
      #expect(AskingOrder.allows(id, history.asked, today))
    }
  }

  @Test func aFileFromBeforeStillReadsAndABrokenEntryAsksNothingAgain() throws {
    let old = try JSONDecoder().decode(History.self, from: Data(#"{"skipsInARow": 1}"#.utf8))
    #expect(old.asked.isEmpty && old.skipsInARow == 1)
    let broken = try JSONDecoder().decode(
      History.self, from: Data(#"{"asked": {"ask-coffee": 3}}"#.utf8))
    #expect(broken.answeredQuestions.contains("ask-coffee"))
  }
}
