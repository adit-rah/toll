import Foundation
import Promises
import QuestionPages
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
    /// Notes about the files and the app's own faults. They say nothing about anyone.
    case ownNote
  }

  /// By the file's name in the list. What an earlier version left goes together.
  static let shown: [String: Shown] = [
    "plan.json": .goes(.plan), "all-nights.json": .goes(.plan),
    "sunday.json": .goes(.plan), "leaving.json": .goes(.plan), "kept-times.json": .goes(.plan),
    "bad-night.json": .goes(.plan), "alarm.json": .goes(.messages), "zones.json": .goes(.plan),
    "opening": .ownNote, "told.json": .ownNote,
    "evening.json": .goes(.tasks), "setup.json": .goes(.plan), "health.json": .goes(.plan),
    "start.json": .goes(.windows),
    "calendar.json": .goes(.plan), "guesses.json": .goes(.plan),
    "messages.json": .goes(.messages), "alarms": .goes(.messages), "message.": .goes(.messages),
    "settings.json": .goes(.windows),
    "erasing.json": .ownNote, "app.refresh": .ownNote, "erasing-ready.json": .ownNote,
    "phone.mark": .ownNote,
    "trials.json": .goes(.plan), "day.json": .goes(.plan), "zone-said.json": .goes(.plan),
    "upkeep.json": .ownNote, "night.json": .goes(.windows), "choices.json": .goes(.plan),
    "home": .goes(.locks), "lock.json": .goes(.locks), "lock-spare.json": .goes(.locks),
    "lock-beside.json": .goes(.locks), "lock-looking": .goes(.locks), "lock-line": .goes(.locks),
    "lock-out": .goes(.locks),
    "lock-feel.json": .goes(.locks), "asked.json": .goes(.locks),
    "phone-said.json": .ownNote,
    "lock.aside-": .goes(.locks), "lock": .goes(.locks),
    "friends.json": .goes(.friends), "post.box": .goes(.friends), "post.keys.": .goes(.friends),
    "post.off.": .goes(.friends),
    "post.closing.": .goes(.friends), "post.device": .goes(.friends),
    "post.friend.": .goes(.friends), "post.link.": .goes(.friends),
    "post.removed.": .goes(.friends), "post.outbox": .goes(.friends),
    "post.inbox": .goes(.friends), "box": .goes(.friends),
    "friends-widget.json": .goes(.friends), "friends": .goes(.friends),
    "widget-day.json": .goes(.plan), "widget-answer.json": .goes(.locks),
    "evening": .goes(.plan),
    "window-gift.": .stays(.gifts), "view.json": .goes(.windows),
    "window-nights": .goes(.windows), "shared-window": .goes(.windows),
    "phone-test/entries.txt": .goes(.earlier), "phone-test/": .goes(.earlier),
    "phone-test-probe": .goes(.earlier), "phone-test.txt": .goes(.earlier),
    "phone-test.sync": .goes(.earlier), "phonetest.": .goes(.earlier),
    "phonetest": .goes(.earlier), "what-happened.txt": .goes(.earlier),
  ]

  static func shown(_ saved: Saved) -> Shown? {
    if saved.age != .now { return .goes(.earlier) }
    if Saved.lockTimers.contains(saved.file.id) { return .goes(.locks) }
    // What waits to be saved in a file is said with that file.
    let waitsFor = Saved.all.first { $0.waiting == saved }
    return shown[(waitsFor ?? saved).file.id]
  }

  @Test func everySavedFileIsOnThePageThatDeletesIt() {
    for saved in Saved.all {
      #expect(Self.shown(saved) != nil, "nothing on the page covers \(saved.id)")
    }
    let words = DeleteWords()
    for reminders in [true, false, nil] {
      var now = at(18, 20)
      now.allowed[.reminders] = reminders
      let page = DeleteAll.page(.deleteEverything, .init(), now)
      let said =
        Goes.allCases.map { words.goes($0, reminders: reminders) }
        + Stays.allCases.map { words.stays($0, reminders: reminders) }
      #expect(page.bullets == said.map(\.text.plain))
    }
  }

  @Test func theStepsStillToGoAreTheDeletingsOwn() {
    #expect(Set(Deleting.Step.allCases.map(\.rawValue)) == Set(Erased.allCases.map(\.rawValue)))
  }

  // MARK: Facts

  /// None is saved, and none is about the person: why the lock said no to a tap, at once or after the
  /// page had turned, that one isn't saved yet, the question on the home screen, what the plan's newest offer says there, the
  /// shop's prices, the alarms still to ring, which the alarm's own page shows, how a gift being sent
  /// is going, which isn't kept, and whether iPhone has more to ask about Health.
  static let notAboutThem: Set<String> = [
    "lock.refused", "lock.refusedLate", "lock.unsaved", "home.question", "plan.offerSaid",
    "windows.giftPrices",
    "alarm.planned", "alarms.held", "windows.giftNews", "health.moreToAsk",
  ]

  /// Apple keeps what they bought, and their windows have a page. It stays, as deleting says.
  static let theirWindows: Set<String> = ["windows.own"]

  /// Where the plan itself stands, which its own pages say. Deleting one alone would change nothing, or
  /// lift a stop that's there for their health: the answers behind them have rows here, and all of it
  /// goes with "Delete everything".
  static let thePlansOwn: Set<String> = [
    "plan.moved", "plan.earlierStopped", "plan.answeredTonight", "plan.reviewDue",
    "plan.reviewsMonthly", "plan.asks",
    "plan.lastReview", "plan.asksAfternoons",
  ]

  /// That they called last night bad. It ends by itself once they've slept. Until then a line about
  /// driving rests on it, so it can't be taken back here.
  static let endsByItself: Set<String> = ["lastNight.calledBad"]

  /// Passing, and worked out again each day from what does have a row. What today's test asks for and
  /// how many nights are ready go with "Your tests". Today's gaps go with the calendar, and what the
  /// night before a big day would have goes with that day. The nights setup draws are the ones behind
  /// the sleep times, and go when those are deleted.
  static let passing: Set<String> = [
    "test.ready", "test.habit", "test.habits", "test.day", "test.days", "test.at",
    "gaps.offered", "gaps.end", "gaps.start", "gaps.not-now", "plan.secondAlarm",
    "plan.comingUpTimes", "sleeps.found", "sleep.sevenForFourWeeks",
  ]

  /// Why the plan is waiting: a change of time zone still settling, or a full week. Without them it
  /// would suggest something in the wrong week. The next one takes the place of the last.
  static let whyItWaits: Set<String> = ["plan.zoneChanged", "plan.lastZoneChange", "plan.fullWeek"]

  /// Held only while it's true, and changed or ended on a page of its own.
  static let haveTheirOwnPage: Set<String> = ["plan.fullWeekDays", "plan.shifts"]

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
    let elsewhere = Self.notAboutThem.union(Self.thePlansOwn).union(Self.theirWindows)
      .union(Self.endsByItself).union(Self.passing).union(Self.whyItWaits)
      .union(Self.haveTheirOwnPage)
    #expect(declared.subtracting(onThePage).subtracting(elsewhere) == [])
    #expect(elsewhere.isSubset(of: declared) && elsewhere.isDisjoint(with: onThePage))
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
      fact(.recentWakeUps, [WakeUp(night, time)]), fact(.sleepTracked, true),
      fact(.recentSleepStarts, [SleepStart(night, TimeOfDay(0, 40))]), fact(.wantsMoreSleep, true),
      fact(.opensCurtains, true),
      fact(.twelveWeeks, TwelveWeeks(.longer, before: 400, after: 420)),
      fact(.illNights, [night]), fact(.comingUp, ComingUp(first: night, last: night)),
      fact(.ramadan, KeptRowTests.ramadan), fact(.freeTimeWas, [true, false]),
      fact(.freeMinutes, [FreeMinutes(night: night, minutes: 60)]),
      fact(.leaveOpen, LeaveOpenAsk(times: 5, weeks: 2, yes: .skipTonight)),
      fact(.fewerNights, FewerNightsAsk(weeks: 8, late: [6, 7], yes: .skipTonight)),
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

  @Test func lessSleepAfterTwelveWeeksHasNoLine() {
    var now = at(18, 20)
    now.facts = Facts()
    now.facts[.twelveWeeks] = Fact(
      TwelveWeeks(.shorter, before: 420, after: 400), source: .measured(nights: 56), asOf: now.now)
    #expect(WorkedOut.page(.workedOut, .init(), now).rows.map(\.id) == ["sky"])
  }

  @Test func whatWasLearnedAboutTheirNightsSaysWhatItIs() {
    var now = at(18, 20)
    now.facts = Facts()
    now.facts[.leaveOpen] = Fact(
      LeaveOpenAsk(times: 5, weeks: 2, yes: .skipTonight), source: .measured(nights: 14),
      asOf: now.now)
    now.facts[.fewerNights] = Fact(
      FewerNightsAsk(weeks: 8, late: [7, 6], yes: .skipTonight), source: .measured(nights: 56),
      asOf: now.now)
    let rows = WorkedOut.page(.workedOut, .init(), now).rowLines
    #expect(
      rows.contains {
        $0.hasPrefix("Unlocking at night / From your nights") && $0.contains("5 times")
      })
    #expect(
      rows.contains {
        $0.hasPrefix("Nights that ran later / From your nights") && $0.contains("Friday, Saturday")
      }, "\(rows)")
  }

  @Test func theEarliestTimeTheyFellAsleepIsTheEveningsAndNotMidnights() {
    var now = at(18, 20)
    now.facts = Facts()
    let starts = [TimeOfDay(0, 40), TimeOfDay(23, 10), TimeOfDay(23, 55)]
    now.facts[.recentSleepStarts] = Fact(
      starts.map { SleepStart(now.night, $0) }, source: .measured(nights: 3), asOf: now.now)
    let row = WorkedOut.page(.workedOut, .init(), now).rowLines.first ?? ""
    #expect(row.hasPrefix("When you fell asleep / From 3 nights"))
    #expect(row.contains("11:10 pm to 12:40 am"), "\(row)")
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
