import Foundation
import Promises
import StageRules
import Testing

@testable import Diary

@Suite struct StepTests {
  let clock = Clock()

  @Test func stepsAreSaidByName() {
    let diary = clock.diary()
    let unlock = PageID("unlock")
    diary.note(.started)
    diary.note(.cameToFront)
    diary.note(.stage(.page(.tonight)))
    diary.note(.stage(.input(.tap("urgent"), on: .tonight)))
    diary.note(.stage(.ignored(.tap("urgent"), on: .tonight)))
    diary.note(.stage(.input(.choose("need", "urgent"), on: unlock)))
    diary.note(.stage(.input(.toggle("copy", true), on: .settings)))
    diary.note(.stage(.input(.step("starts", -1), on: PageID("free-time"))))
    diary.note(.stage(.input(.move("tasks", to: 2), on: PageID("edit-home"))))
    diary.note(.stage(.wayOut))
    diary.note(.stage(.tab(.settings)))
    diary.note(.iPhone(.screenTime, false))
    diary.note(.iPhone(.chooseApps, nil))
    diary.note(.left)
    #expect(
      diary.said == [
        "app started", "came to the front", "page tonight", "tap urgent on tonight",
        "ignored tap urgent on tonight", "choose need urgent on unlock",
        "toggle copy on on settings", "step starts down on free-time",
        "move tasks to 2 on edit-home", "way out", "tab settings",
        "iPhone asked for screenTime: no", "iPhone asked for chooseApps: no answer", "left the app",
      ])
  }

  @Test func whatSomeoneChoseTypedOrAnsweredIsLeftOut() {
    let diary = clock.diary()
    let someone = UUID().uuidString
    for (input, page) in [
      (PageInput.type("words", secret), "tasks"), (.choose("keeps", secret), "setup-keeps-up"),
      (.time("time", TimeOfDay(3, 33)), "alarm-time"), (.day("day", clock.now), "away-day"),
      (.tap("friend-\(someone)"), "friends"), (.tap(someone), "friends"),
      (.tap("link-\(String(repeating: "ab", count: 20))"), "friends"), (.tap("a b"), "friends"),
      (.tap("some"), "health-check"), (.tap("no"), "ask-coffee"),
      (.tap("ill"), "something-changed"),
      (.heard(secret), "tasks"), (.leftAlone, "tasks"), (.answered(.health, true), "sleep"),
    ] { diary.note(.stage(.input(input, on: PageID(page)))) }
    diary.note(.stage(.page(PageID("see-a-doctor"))))
    #expect(
      diary.said == [
        "type words on tasks", "choose keeps answered on setup-keeps-up", "time time on alarm-time",
        "day day on away-day", "tap friend-* on friends", "tap * on friends",
        "tap link-* on friends", "tap * on friends", "answered on about-you",
        "answered on ask-coffee", "answered on something-changed", "page about-you",
      ])
  }

  @Test func commandsAreSaidByTheirCaseAlone() throws {
    let (id, link) = (UUID(), try #require(URL(string: "https://example.com/\(secret)")))
    let place = SavedPlace(id: id, name: secret, latitude: 43.6, longitude: -79.4, meters: 100)
    let five = TimeOfDay(5, 0)
    let ramadan = Ramadan(
      first: Night(year: 2026, month: 2, day: 18), suhoor: five, backToSleep: five, up: five,
      lock: five, secondLockName: secret)
    let commands: [(AppCommand, String)] = [
      (.lock(.unlock(.urgent)), "lock.unlock"), (.lock(.savePlace(place)), "lock.savePlace"),
      (.lock(.pause(.ill, until: nil)), "lock.pause"), (.lock(.skipTonight), "lock.skipTonight"),
      (.plan(.told(question: "health", answers: [secret])), "plan.told"),
      (.plan(.ramadan(ramadan)), "plan.set"),
      (.plan(.notIll(Night(year: 2026, month: 2, day: 18))), "plan.set"),
      (.plan(.forget(fact: "health.sleepyByDay")), "plan.forget"),
      (.friends(.invite(secret)), "friends.invite"),
      (.friends(.nameThem(id, secret)), "friends.nameThem"),
      (.friends(.openLink(link)), "friends.openLink"),
      (.evening(.saveTask(id: id, text: secret)), "evening.saveTask"),
      (.own(try OwnCommand("tasks", secret)), "own.tasks"),
      (.answer(message: "ask-coffee", .no), "answer"), (.open(PageID("ill")), "open"),
      (.turn(message: "wakes", on: true), "turn"),
    ]
    for (command, name) in commands { #expect(Quiet.name(command) == name) }
    let steps: [PageStep] = [
      .call(secret), .text(secret), .openLink(link), .share(.notes([secret])),
      .share(.file(secret)), .share(.report([secret])), .ask(.reminders),
    ]
    #expect(
      steps.map(Step.words) == [
        "call", "text", "open a link", "share notes", "share file", "share report",
        "ask reminders",
      ])
  }
}
