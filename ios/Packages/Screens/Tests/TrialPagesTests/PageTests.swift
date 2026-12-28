import Foundation
import Promises
import ScreenCheck
import StandIns
import Testing
import Trials

@testable import TrialPages

@Suite struct TrialPageTests {
  private func choices(_ page: Page) -> [Choice] {
    page.parts.flatMap { if case .choices(_, let all, _, _) = $0 { all } else { [] as [Choice] } }
  }

  private func rows(_ page: Page) -> [Row] {
    page.parts.flatMap { if case .rows(let rows) = $0 { rows } else { [] as [Row] } }
  }

  private func said(_ life: inout Living, _ page: PageID) -> [String] {
    life.page = page
    return [life.drawn.title?.text, life.drawn.lead?.text].compactMap { $0 }
  }

  @Test func invitedToOneChange() {
    var life = Living(.testInvitation)
    #expect(life.drawn.title?.text == "Try one change.")
    #expect(life.drawn.layout == .whole)
    #expect(life.drawn.lead?.text.hasSuffix("until the answer is clear.") == true)
    life.tap("choose")
    #expect(life.drawn.title?.text == "What do you think keeps you up most?")
    #expect(choices(life.drawn).count == 5)
    life.choose("habit", "else")
    #expect(choices(life.drawn).count == 4)
    life.page = .testChoose
    life.choose("habit", "lateCoffee")
    #expect(life.drawn.title?.text == "Your test: coffee")
    #expect(life.drawn.lead?.text.hasSuffix("The first look is after 20\u{a0}days.") == true)
  }

  @Test func justStartedNamesTheNextLookAndNoEnd() {
    var life = Living()
    life.start()
    #expect(life.page == .testRunning)
    #expect(life.drawn.title?.text == "Next look on Tuesday, January\u{a0}19")
    #expect(life.now.own.trials?.all.last?.pair.second == nil)
    #expect(life.now.own.trials?.all.last?.until != nil)
    #expect(life.sent.count == 1)
    life.page = .tests
    #expect(rows(life.drawn).first?.name.text == "Coffee")
    #expect(rows(life.drawn).first?.detail?.text == "Next look on Tuesday, January\u{a0}19")
  }

  @Test func beforeTheFirstLook() {
    var life = Living()
    life.start()
    life.live(to: 6)
    #expect(said(&life, .testRunning).first == "Next look on Tuesday, January\u{a0}19")
    #expect(
      said(&life, .testToday).last
        == "Day 6 of your coffee test. Next look in 15\u{a0}days.")
  }

  @Test func notClearYet() {
    var life = Living()
    life.start()
    life.live(to: 21, spread: 120)
    #expect(life.verdict == nil)
    #expect(
      said(&life, .testRunning) == ["Not clear yet.", "Next look in 10\u{a0}days."])
    life.page = .tests
    #expect(rows(life.drawn).first?.detail?.text == "Not clear yet. Next look in 10\u{a0}days.")
  }

  @Test func itHelped() throws {
    var life = Living()
    life.start()
    life.live(to: 21, sooner: 35, spread: 4)
    #expect(life.verdict?.kind == .helped)
    #expect(said(&life, .testReady).first == "Your coffee test has an answer.")
    life.tap("see")
    #expect(life.drawn.title?.text == "Skipping late coffee helped.")
    #expect(life.drawn.lead?.text == "You fell asleep about 35\u{a0}minutes earlier.")
    let chart = try #require(
      life.drawn.parts.compactMap { if case .chart(let c) = $0 { c } else { nil } }.first)
    #expect(chart.series.map(\.name.text) == ["No coffee", "Ordinary days"])
    life.tap("keep")
    #expect(choices(life.drawn).map(\.id) == ["lateCoffee", "more", "none"])
    var again = life
    again.choose("keep", "more")
    #expect(again.drawn.title?.text == "Your test: coffee")
    again.tap("start")
    #expect(again.now.own.trials?.all.count == 2)
    life.choose("keep", "lateCoffee")
    #expect(life.now.own.trials?.rules.map(\.habit) == [.lateCoffee])
    life.page = .tests
    #expect(rows(life.drawn).map(\.detail?.text) == ["You kept this"])
    #expect(life.drawn.main?.id == "new")
  }

  @Test func noBigDifference() {
    var life = Living()
    life.start()
    life.live(to: 21, spread: 4)
    #expect(life.verdict?.kind == .noBigDifference)
    #expect(
      said(&life, .testNights) == ["Late coffee makes no big difference for you."])
  }

  @Test func ninetyDaysAndNoClearAnswer() {
    var life = Living()
    life.start()
    life.live(to: 91, spread: 240)
    #expect(life.verdict == Verdict(.noClearAnswer, days: 90))
    #expect(
      said(&life, .testNights)
        == ["90\u{a0}days, and no clear answer.", "We’d leave this one."])
    #expect(said(&life, .testReady).first == "Your coffee test is over.")
  }

  @Test func stoppedByThem() {
    var life = Living()
    life.start()
    life.live(to: 7)
    life.page = .testRunning
    life.tap("end")
    #expect(life.drawn.title?.text == "You ended the test.")
    #expect(life.drawn.lead?.text == "Your 6\u{a0}nights are saved.")
    life.tap("again")
    #expect(life.drawn.title?.text == "Your test: coffee")
  }

  @Test func threeWeeksWithNoNightsStopIt() {
    var life = Living()
    life.start()
    life.live(to: 30, missing: Set(1...40))
    #expect(life.verdict?.kind == .noClearAnswer)
    life.page = .testNights
    #expect(life.drawn.title?.text == "Your tests")
  }

  @Test func pausedAndTheNextLookMovesOn() {
    var life = Living()
    life.start()
    life.live(to: 5)
    life.now.situation = [.ill]
    life.live(from: 6, to: 27)
    #expect(life.verdict == nil)
    #expect(
      said(&life, .testRunning) == ["Your test is paused.", "These days aren’t counted."])
    #expect(said(&life, .testToday) == ["Your test is paused."])
    #expect(life.drawn.others.isEmpty)
    life.page = .tests
    #expect(rows(life.drawn).first?.detail?.text == "Paused")
    // 22 days of a break end nothing, and count for nothing.
    life.now.situation = []
    life.live(from: 28, to: 28)
    #expect(said(&life, .testRunning).first == "Next look on Wednesday, February\u{a0}10")
  }

  @Test func somethingBigComingPausesIt() {
    var life = Living()
    life.start()
    life.live(to: 5)
    life.now.situation = [.somethingBig]
    life.live(from: 6, to: 6)
    #expect(said(&life, .testRunning).first == "Your test is paused.")
  }

  @Test func leftOutForADay() {
    var life = Living()
    life.start()
    life.live(to: 3)
    life.page = .testToday
    life.tap("leave-out")
    #expect(life.closed)
    #expect(life.drawn.title?.text == "Today is an ordinary day.")
    #expect(life.drawn.others.isEmpty)
    #expect(said(&life, .testRunning).first == "Next look on Wednesday, January\u{a0}20")
  }

  @Test func openedAgainAfterAKill() throws {
    var life = Living()
    life.start()
    life.live(to: 21, spread: 120)
    let before = said(&life, .testRunning)
    try life.openAgain()
    #expect(said(&life, .testRunning) == before)
    life.page = .testStart
    #expect(life.drawn.title?.text == "Your tests")
  }

  @Test func aTenDayTestFromBeforeIsStillDrawn() {
    var life = Living()
    let around = Around(life.now)
    var dice = Dice(seed: 5)
    let pair = Pair(
      Change(.lateCoffee, at: .init(14, 50)), Change(.brightLights, at: .init(22, 0)))
    life.now.own.trials?.carryOut(.start(pair), around, using: &dice)
    #expect(said(&life, .testRunning).first == "Results on Saturday, January\u{a0}9")
    life.be(11)
    #expect(said(&life, .testReady).first == "Your 10\u{a0}nights are ready to see.")
    #expect(said(&life, .testNights).first == "Your 10\u{a0}nights, side by side")
    life.page = .testKeep
    #expect(choices(life.drawn).map(\.id) == ["lateCoffee", "brightLights", "none"])
  }

  @Test func withNoNightsToCompareThePageSaysWhatIsMissing() {
    var life = Living()
    life.now.facts[.recentSleepStarts] = nil
    life.page = .tests
    #expect(life.drawn.lead?.text == "Dusk can’t see when you sleep.")
    #expect(life.drawn.main == nil)
    life = Living()
    life.page = .tests
    #expect(life.drawn.lead == nil && life.drawn.main?.id == "new")
  }

  @Test func nothingForAnyoneWithoutAClearAnswer() {
    for answer in [nil, HealthAnswer.notAsked, .careful] {
      for page in TenDays.pages {
        var life = Living()
        life.start()
        life.sent = []
        life.now.facts[.healthAnswer] = answer.map { Fact($0, source: .told, asOf: life.now.now) }
        life.page = page
        #expect(life.drawn.title?.text == "Tests are off.")
        for id in ["new", "choose", "start", "again", "leave-out", "keep"] { life.tap(id) }
        life.choose("habit", "lateCoffee")
        #expect(life.sent.isEmpty)
        #expect(life.page == page)
      }
    }
  }

  @Test func nothingStartsBeforeWhatIsKeptIsRead() {
    var life = Living(.testStart)
    life.now.own.trials = nil
    #expect(life.drawn.title?.text == "Your tests")
    life.tap("start")
    #expect(life.sent.isEmpty)
  }

  /// Everything a tap can reach, at each stage a test can be in.
  @Test func nothingIsWrongAtAnyStage() {
    var moments: [Snapshot] = []
    for habit in Habit.allCases.map(\.rawValue) + ["unsure"] {
      var life = Living()
      moments.append(life.now)
      if let one = Habit(rawValue: habit), Habit.more.contains(one) {
        life.page = .testMore
        life.choose("habit", habit)
        life.tap("start")
      } else {
        life.start(habit)
      }
      moments.append(life.now)
      for day in [1, 6, 22] {
        life.live(from: day, to: day, spread: 4)
        moments.append(life.now)
      }
      life.page = .testKeep
      life.choose("keep", "none")
      moments.append(life.now)
    }
    var ended = Living()
    ended.start()
    ended.be(4)
    ended.page = .testRunning
    ended.tap("end")
    moments.append(ended.now)
    let robot = Robot(TenDays.self, at: moments)
    #expect(robot.faults == [])
    #expect(robot.opens == [])
  }

  @Test func nothingIsWrongForAnyone() {
    let robot = Robot(TenDays.self)
    #expect(robot.faults == [])
    #expect(robot.opens == [PageID("health-check")])
  }
}
