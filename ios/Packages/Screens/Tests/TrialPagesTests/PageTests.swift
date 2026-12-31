import Foundation
import Pages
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

  @Test func startingOneAsInThePictures() {
    var life = Living(.testInvitation)
    #expect(life.drawn.title?.text == "Try two changes for 10\u{a0}days.")
    #expect(life.drawn.layout == .view)
    life.tap("choose")
    #expect(life.drawn.title?.text == "What do you think keeps you up most?")
    #expect(choices(life.drawn).count == 5)
    life.choose("habit", "else")
    #expect(life.drawn.title?.text == "Choose a habit to test.")
    #expect(choices(life.drawn).count == 4)
    life.page = .testChoose
    life.choose("habit", "lateCoffee")
    #expect(life.drawn.title?.text == "Your test: coffee and lights")
    #expect(life.drawn.lead?.text.contains("mixes the order.") == true)
    life.tap("start")
    #expect(life.page == .testRunning)
    #expect(life.drawn.title?.text == "Results on Saturday, January\u{a0}9.")
    // Whoever keeps the test tells the plan, which also hears of one that ends by itself.
    #expect(life.sent.count == 1)
    life.tap("done")
    #expect(life.closed)
  }

  @Test func theListWhileOneIsOn() throws {
    var life = Living()
    life.start()
    life.be(6)
    life.page = .tests
    let rows = life.drawn.parts.flatMap { if case .rows(let r) = $0 { r } else { [] as [Row] } }
    #expect(rows.count == 1)
    #expect(rows[0].name.text == "Coffee and lights")
    #expect(rows[0].detail?.text == "Day 6 of 10. Results on Saturday, January\u{a0}9")
    #expect(life.drawn.main == nil)
  }

  @Test func todayAndLeavingItOut() {
    var life = Living()
    life.start()
    var titles: Set<String> = []
    for day in 1...10 {
      life.be(day)
      life.page = .testToday
      titles.insert(life.drawn.title?.text ?? "")
      #expect(life.drawn.lead?.text == "Day \(day) of 10 in your coffee and lights test.")
    }
    #expect(titles.count == 2)
    life.tap("leave-out")
    #expect(life.closed)
    #expect(life.drawn.title?.text == "Today is an ordinary day.")
    #expect(life.drawn.others.isEmpty)
    life.page = .testRunning
    #expect(life.drawn.title?.text == "Results on Sunday, January\u{a0}10.")
  }

  @Test func endingEarly() {
    var life = Living()
    life.start()
    life.be(7)
    life.page = .testRunning
    life.tap("end")
    // Asked once: nothing is ended yet, and keeping going is the filled button.
    #expect(life.drawn.title?.text == "End the test?")
    #expect(life.drawn.main?.label.text == "Keep going")
    #expect(life.now.own.trials?.all.last?.ended == nil)
    life.tap("end-now")
    #expect(life.drawn.title?.text == "You ended the test.")
    #expect(life.drawn.lead?.text == "Your 6\u{a0}nights are saved.")
    #expect(life.now.own.trials?.all.last?.ended == .byThem)
    life.tap("again")
    #expect(life.drawn.title?.text == "Your test: coffee and lights")
  }

  @Test func theNightsSideBySideAndNoWinner() throws {
    var life = Living()
    life.start()
    life.be(11)
    life.page = .testReady
    #expect(life.drawn.title?.text == "Your 10\u{a0}nights are ready to see.")
    life.tap("see")
    #expect(life.drawn.title?.text == "Your 10\u{a0}nights, side by side")
    let chart = try #require(
      life.drawn.parts.compactMap { if case .chart(let c) = $0 { c } else { nil } }.first)
    #expect(chart.marks.count == 10)
    #expect(chart.marks.count(where: \.second) == 5)
    #expect(chart.series.map(\.name.text) == ["No coffee", "Dim lights"])
    #expect((2...5).contains(chart.lines.count))
    #expect(chart.lines.first.map { $0.at <= chart.marks.compactMap(\.from).min()! } == true)
    let said = "\(life.drawn)".lowercased()
    for word in ["better", "worse", "helped", "winner", "earlier by", "difference"] {
      #expect(!said.contains(word))
    }
  }

  @Test func keepingOne() {
    var life = Living()
    life.start()
    life.be(11)
    life.page = .testKeep
    #expect(
      choices(life.drawn).map(\.id) == ["lateCoffee", "brightLights", "more", "none"])
    life.choose("keep", "brightLights")
    #expect(life.closed)
    #expect(life.now.own.trials?.rules.map(\.habit) == [.brightLights])
    let set = life.sent.contains {
      if case .plan(.setLine(.dimLights, _, _)) = $0 { true } else { false }
    }
    #expect(set)
    life.page = .tests
    let rows = life.drawn.parts.flatMap { if case .rows(let r) = $0 { r } else { [] as [Row] } }
    #expect(rows.map(\.detail?.text) == ["Not for you", "You kept this"])
    #expect(life.drawn.main?.id == "new")
  }

  @Test func bothAgainAndNeither() {
    var life = Living()
    life.start()
    life.be(11)
    life.page = .testKeep
    var again = life
    again.choose("keep", "more")
    #expect(again.page == .testStart)
    again.tap("start")
    #expect(again.now.own.trials?.all.count == 2)
    life.choose("keep", "none")
    #expect(life.now.own.trials?.rules.isEmpty == true)
    #expect(!life.sent.contains { if case .plan(.setLine) = $0 { true } else { false } })
  }

  @Test func tooFewNights() {
    var life = Living()
    life.start()
    life.be(12, missing: Set(1...8))
    for page in [PageID.testReady, .testNights, .testKeep] {
      life.page = page
      #expect(life.drawn.title?.text == "Your tests")
    }
    let rows = life.drawn.parts.flatMap { if case .rows(let r) = $0 { r } else { [] as [Row] } }
    #expect(rows.first?.detail?.text == "Your 2\u{a0}nights are saved.")
    #expect(life.drawn.main?.id == "new")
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
      for day in [1, 6, 11] {
        life.be(day)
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
