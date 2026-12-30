import Foundation
import Pages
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
        "day hidden-1 on hidden-2", "tap hidden-3 on friends", "tap hidden-4 on friends",
        "tap hidden-5 on friends", "tap hidden-6 on friends", "tap hidden-7 on hidden-8",
        "answered on ask-coffee", "answered on something-changed", "page hidden-9",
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
      (.plan(.ramadan(ramadan)), "hidden-1"),
      (.plan(.notIll(Night(year: 2026, month: 2, day: 18))), "hidden-2"),
      (.plan(.forget(fact: "health.sleepyByDay")), "plan.forget"),
      (.friends(.invite(secret)), "friends.invite"),
      (.friends(.nameThem(id, secret)), "friends.nameThem"),
      (.friends(.openLink(link)), "friends.openLink"),
      (.evening(.saveTask(id: id, text: secret)), "evening.saveTask"),
      (.own(try OwnCommand("settings", secret)), "own.settings"),
      (.own(try OwnCommand("health", secret)), "hidden-3"),
      (.answer(message: "ask-coffee", .no), "answer"), (.open(PageID("ill")), "open"),
      (.turn(message: "wakes", on: true), "turn"),
    ]
    var names = Names()
    for (command, name) in commands { #expect(names.command(command) == name) }
    let steps: [PageStep] = [
      .call(secret), .text(secret), .openLink(link), .share(.notes([secret])),
      .share(.file(secret)), .share(.report([secret])), .ask(.reminders),
    ]
    #expect(
      steps.map { Step.words($0, &names) } == [
        "call", "text", "open a link", "share hidden-4", "share file", "share report",
        "ask reminders",
      ])
  }

  /// Whatever it is and however it gets there: a page, a button, a command, a fact's or a part's name, a
  /// file. Two things that are hidden are told apart, and one thing stays the same.
  @Test func whatNobodyListedNeverAppears() throws {
    let diary = clock.diary()
    let (new, other) = (PageID("\(secret)-page"), PageID("other-\(secret)"))
    diary.note(.started)
    for page in [new, other, new, .tonight] {
      diary.note(.stage(.page(page)))
      // "yes" is listed, and says too much on a page that isn't.
      for id in ["\(secret)-row", "yes", "\(secret)-row", "\(secret)"] {
        diary.note(.stage(.input(.tap(id), on: page)))
        diary.note(.stage(.ignored(.toggle(id, true), on: page)))
        diary.note(.stage(.input(.choose("need", id), on: page)))
        diary.note(.stage(.input(.move(id, to: 3), on: page)))
      }
    }
    diary.outside(.own(try OwnCommand(secret, 1)), nil)
    diary.outside(.open(new), nil)
    diary.outside(.plan(.forget(fact: secret)), nil)
    let file = FileLook("\(secret).json", .data(Data("{}".utf8)), false)
    let gone = FileLook("gone-\(secret).json", .nothing, false)
    diary.add { "file \($0.file("\(secret).json")) read" }
    var now = snapshot(at: clock.now)
    now.snag = Snag(
      app: "", iOS: "", phone: "",
      events: [.init(.lost, times: 1, last: nil, file: "\(secret).json", error: nil)])
    let report = diary.report(
      StateNow(
        app: "", iOS: "", up: [], off: [], standingIn: [], files: [file, gone], snapshot: now))
    #expect(!report.contains(secret))
    let said = diary.said
    #expect(said[1] == "page hidden-1" && said[2] == "tap hidden-2 on hidden-1")
    #expect(said.contains("ignored toggle hidden-2 on hidden-1"))
    #expect(!said.contains { $0.contains("yes on hidden") || $0.contains("on on hidden") })
    #expect(said.filter { $0 == "page hidden-1" }.count == 2)
    let hidden = said.last?.split(separator: " ")[1] ?? ""
    #expect(!report.contains("Not there"))
    #expect(report.contains("- \(hidden): ") && report.contains("lost, \(hidden), 1 times"))
  }

  /// Which of its things another run had too isn't kept, so no number stands for two.
  @Test func aNumberIsForOneThingInTheWholeReport() {
    let diary = clock.diary()
    for page in ["ill", "new-baby", "ill"] {
      diary.note(.started)
      diary.note(.stage(.page(PageID(page))))
      diary.note(.stage(.page(PageID(page))))
    }
    #expect(
      diary.said.filter { $0 != "app started" } == [1, 1, 2, 2, 3, 3].map { "page hidden-\($0)" })
  }
}
