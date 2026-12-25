import Foundation
import Promises
import SavedFiles
import StandIns
import Testing

@testable import SettingsPages

/// Everything the app keeps or knows is on a page. A new file or a new fact fails here until one shows
/// it.
@Suite struct EverythingTests {
  enum Shown: Equatable {
    case goes(Goes)
    case stays(Stays)
    /// The deleting's own notes. They say nothing about anyone, and go last.
    case ownNote
  }

  /// By the file's name in the list. What an earlier version left goes together.
  static let shown: [String: Shown] = [
    "plan.json": .goes(.plan), "all-nights.json": .goes(.plan),
    "setup.json": .goes(.plan), "health.json": .goes(.plan), "start.json": .goes(.windows),
    "messages.json": .goes(.messages), "alarms": .goes(.messages), "message.": .goes(.messages),
    "settings.json": .goes(.windows),
    "erasing.json": .ownNote, "erasing-ready.json": .ownNote, "phone.mark": .ownNote,
    "lock.json": .goes(.locks), "lock-spare.json": .goes(.locks),
    "lock-beside.json": .goes(.locks), "lock-looking": .goes(.locks),
    "lock.aside-": .goes(.locks), "lock": .goes(.locks),
    "friends.json": .goes(.friends), "post.box": .goes(.friends), "post.keys.": .goes(.friends),
    "post.off.": .goes(.friends),
    "post.closing.": .goes(.friends), "post.device": .goes(.friends),
    "post.friend.": .goes(.friends), "post.link.": .goes(.friends),
    "post.removed.": .goes(.friends), "post.outbox": .goes(.friends),
    "post.inbox": .goes(.friends), "box": .goes(.friends),
    "window-gift.": .stays(.gifts),
    "phone-test/entries.txt": .goes(.earlier), "phone-test/": .goes(.earlier),
    "phone-test-probe": .goes(.earlier), "phone-test.txt": .goes(.earlier),
    "phone-test.sync": .goes(.earlier), "phonetest.": .goes(.earlier),
    "phonetest": .goes(.earlier),
  ]

  static func shown(_ saved: Saved) -> Shown? {
    if saved.age != .now { return .goes(.earlier) }
    if Saved.lockTimers.contains(saved.file.id) { return .goes(.locks) }
    return shown[saved.file.id]
  }

  @Test func everySavedFileIsOnThePageThatDeletesIt() {
    for saved in Saved.all {
      #expect(Self.shown(saved) != nil, "nothing on the page covers \(saved.id)")
    }
    let page = DeleteAll.page(.deleteEverything, .init(), at(18, 20))
    let words = DeleteWords()
    let said = Goes.allCases.map(words.goes) + Stays.allCases.map(words.stays)
    #expect(page.bullets == said.map(\.text.plain))
  }

  @Test func theStepsStillToGoAreTheDeletingsOwn() {
    #expect(Set(Deleting.Step.allCases.map(\.rawValue)) == Set(Erased.allCases.map(\.rawValue)))
  }

  // MARK: Facts

  /// None is saved, and none is about the person: why the lock said no to a tap, the question on the
  /// home screen, and the mornings the plan will wake them, which the alarm's own page shows.
  static let notAboutThem: Set<String> = ["lock.refused", "home.question", "alarm.planned"]

  /// Every fact any package declares, read from the code.
  static func declared() throws -> Set<String> {
    let packages = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
    let files = FileManager.default.enumerator(at: packages, includingPropertiesForKeys: nil)
    var found: Set<String> = []
    while let file = files?.nextObject() as? URL {
      if file.lastPathComponent.hasPrefix(".build") { files?.skipDescendants() }
      guard file.pathExtension == "swift", file.path.contains("/Sources/"),
        !file.path.contains("/SettingsPages/")
      else { continue }
      let code = try String(contentsOf: file, encoding: .utf8)
      for block in code.components(separatedBy: "extension FactKey").dropFirst() {
        let body = block.components(separatedBy: "\n}").first ?? block
        found.formUnion(body.matches(of: /init\("([^"]+)"\)/).map { String($0.1) })
      }
      found.formUnion(code.matches(of: /FactKey(?:<[^>]+>)?\("([^"]+)"\)/).map { String($0.1) })
    }
    return found
  }

  @Test func everyFactIsOnThePageThatCorrectsIt() throws {
    let declared = try Self.declared()
    #expect(declared.contains("asleep.settled") && declared.contains("home.question"))
    let onThePage = Set(KnownRow.all.flatMap(\.facts))
    #expect(declared.subtracting(onThePage).subtracting(Self.notAboutThem) == [])
    #expect(onThePage.subtracting(declared) == [])
  }

  /// One of each fact, alone, still gives a row, and that row can be deleted.
  @Test func eachFactAloneCanBeSeenAndDeleted() {
    let night = at(18, 20).night
    let time = TimeOfDay(9)
    func fact<V>(_ key: FactKey<V>, _ value: V) -> (String, Facts) {
      var facts = Facts()
      facts[key] = Fact(value, source: .told, asOf: moment(18, 20))
      return (key.id, facts)
    }
    let all = [
      fact(.asleep, time), fact(.asleepWeekend, time), fact(.awake, time),
      fact(.awakeWeekend, time), fact(.fallsAsleepInDay, true), fact(.lastNightMinutes, 400),
      fact(.lastNight, Span(lock: moment(1, 0), unlock: moment(7, 0))),
      fact(.drinksCoffeeLate, true), fact(.naps, true), fact(.beenOutside, true),
      fact(.weekendsAreTheirs, true), fact(.testRunning, true), fact(.leavingChanges, true),
      fact(.leavesHome, time), fact(.firstStartTomorrow, time), fact(.nightsRanLater, 9),
      fact(.weekendLaterMinutes, 75), fact(.nightsKnown, 28), fact(.weeknightSleepMinutes, 430),
      fact(.bigDay, night), fact(.healthAnswer, .clear),
      fact(.recentWakeUps, [WakeUp(night, time)]),
    ]
    // Whether a time has settled is said on that time's own page.
    let covered = Set(all.map(\.0)).union([FactKey.sleepSettled.id])
    #expect(Set(KnownRow.all.flatMap(\.facts)) == covered)
    for (id, facts) in all {
      var now = at(18, 20)
      now.facts = facts
      let page = WorkedOut.page(.workedOut, .init(), now)
      #expect(page.rows.count == 2, "\(id) has no row beside the sky's")
      var state = WorkedOut.State()
      let row = page.rows.first { $0.id != "sky" }?.id ?? ""
      #expect(WorkedOut.tap(.tap(row), on: .workedOut, &state, now) == [.go(.known)])
      #expect(WorkedOut.page(.known, state, now).buttons.last == "Delete")
      let steps = WorkedOut.tap(.tap("delete"), on: .known, &state, now)
      #expect(steps.count > 1 && steps.last == .back, "\(id)")
    }
  }

  @Test func everyAnswerTheyGaveThePlanCanBeSeenAndDeleted() {
    // The review that was looked through takes no answer, so there's none to see.
    for question in PlanQuestion.allCases where question != .reviewed {
      var now = at(18, 20)
      now.facts = Facts()
      now.tell([question: ["yes"]])
      let page = WorkedOut.page(.workedOut, .init(), now)
      #expect(page.rows.count == 2, "\(question)")
      #expect(page.rows.first?.detail?.text == "You told Dusk", "\(question)")
    }
  }
}
