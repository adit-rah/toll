import Foundation
import Messages
import Promises
import StandIns
import Testing
import WidgetRules

private let person = People.cantStopThinking

private func written(at now: Date, _ change: (inout WidgetDay) -> Void = { _ in }) -> WidgetDay {
  var written = day(person, at: now)
  // Their tasks line, early enough to be asked while it's still today.
  written.days = written.days.map { day in
    let early = at(22, 30, person).addingTimeInterval(
      day.night == Night(containing: now, in: person.calendar) ? 0 : 86_400)
    return WidgetDay.Day(
      night: day.night,
      lines: day.lines.map {
        $0.line == .tomorrowsTasks ? WidgetDay.Line(line: $0.line, at: early) : $0
      })
  }
  written.mayGetUp = true
  change(&written)
  return written
}

private func shown(
  at now: Date, _ size: WidgetSize, _ held: WidgetDay, history: History = .init()
) -> WidgetCard {
  let calendar = person.calendar
  return WidgetRule.card(
    at: now, in: calendar, WidgetInputs(answer: answer(person, at: now), day: held),
    Messenger(
      appName: "Name", plan: DayPlan(held, calendar: calendar), history: history,
      calendar: { calendar }), size: size)
}

private let evening = at(22, 50, person)
private let morning = at(9, 0, person).addingTimeInterval(86_400)

private func shortNight(_ now: Date) -> WidgetDay {
  written(at: now) {
    $0.slept = .init(night: Night(containing: now, in: person.calendar), minutes: 260)
  }
}

@Test func theLargeOneAsksForTomorrowsTasks() {
  let card = shown(at: evening, .large, written(at: evening))
  #expect(card.said == "Write tomorrow’s tasks? You’ll see them at 7:00 am.")
  #expect(card.buttons.map(\.label) == ["Write them", "Not tonight"])
  #expect(card.buttons.map(\.tap) == [.open("tasks"), .notTonight(message: "write-tasks")])
}

@Test func theTasksAreNotAskedForOnceWritten() {
  let held = written(at: evening) {
    $0.tasksWritten = Night(containing: evening, in: person.calendar)
  }
  #expect(!shown(at: evening, .large, held).said.contains("tasks"))
}

@Test(arguments: [WidgetSize.wide, .small, .lockRectangle])
func onlyTheLargeOneAsksForTasks(size: WidgetSize) {
  #expect(!shown(at: evening, size, written(at: evening)).said.contains("tasks"))
}

@Test func theLargeOneAsksHowTheySleptAfterAShortNight() {
  let card = shown(at: morning, .large, shortNight(morning))
  #expect(card.said == "How did you sleep last night? If you feel sleepy, don’t drive.")
  #expect(card.buttons.map(\.label) == ["Well", "Badly"])
  #expect(card.buttons.map(\.tap) == [.sleptWell, .sleptBadly])
  // Two answers, so neither is the one that goes on.
  #expect(card.buttons.map(\.filled) == [false, false])
  #expect(card.isPrivate)
}

@Test func bothAnswersAreTheAppsOwnAndOnlyBadlyOpensAPage() {
  let said = AppCommand.answer(message: "how-slept", .yes)
  #expect(WidgetTap.sleptWell.command == said)
  #expect(WidgetTap.sleptBadly.command == said)
  #expect(WidgetTap.sleptWell.thenOpens == nil)
  #expect(WidgetTap.sleptBadly.thenOpens == PageID("plan-for-today"))
  for tap in [WidgetTap.sleptWell, .sleptBadly] { #expect(WidgetTap(text: tap.text) == tap) }
}

@Test func onceAnsweredItIsNotAskedAgain() async {
  let calendar = person.calendar
  let held = shortNight(morning)
  let messenger = Messenger(
    appName: "Name", plan: DayPlan(held, calendar: calendar), history: .init(),
    calendar: { calendar })
  await messenger.answered("how-slept", .yes, at: morning)
  let card = shown(at: morning, .large, held, history: messenger.history)
  #expect(!card.said.contains("How did you sleep"))
}

@Test(arguments: [WidgetSize.wide, .small, .lockRectangle, .lockCircle])
func onlyTheLargeOneAsksHowTheySlept(size: WidgetSize) {
  #expect(!shown(at: morning, size, shortNight(morning)).said.contains("How did you sleep"))
}

/// The small one stands in StandBy, and the others on the Lock Screen.
@Test(arguments: [WidgetSize.small, .lockRectangle, .lockCircle])
func whatALockedPhoneShowsHasNoSleepOfTheirs(size: WidgetSize) {
  let card = shown(at: morning, size, shortNight(morning))
  #expect(!card.said.contains("slept"))
  #expect(!card.voice.contains("slept"))
}

@Test func theWideOneSaysHowLongAndHidesItWhereTheSystemHides() {
  let held = written(at: morning) {
    $0.slept = .init(night: Night(containing: morning, in: person.calendar), minutes: 433)
    // Nothing else of the morning is left to say.
    $0.days = []
  }
  let card = shown(at: morning, .wide, held)
  #expect(card.lead == "You slept")
  #expect(card.isPrivate)
}

@Test(arguments: [
  ("lateCoffee", 10, "No coffee after 2:50 pm today"),
  ("brightLights", 19, "Dim your lights at 10:00 pm"),
])
func aTestsDayIsSaidWithoutItsCount(habit: String, hour: Int, words: String) throws {
  let now = at(hour, 0, person)
  let calendar = person.calendar
  let time =
    habit == "lateCoffee" ? at(14, 50, person).addingTimeInterval(86_400) : at(22, 0, person)
  let held = written(at: now) {
    $0.test = .init(on: now, habit: habit, at: time)
  }
  let card = shown(at: now, .large, held)
  #expect(card.said == words)
  // One sentence, set whole, as its drawing has it.
  #expect(card.big == nil)
  #expect(card.isPrivate)
  #expect(shown(at: now, .small, held).said != words)
}
