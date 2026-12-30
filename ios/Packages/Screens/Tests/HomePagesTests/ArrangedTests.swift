import Foundation
import Pages
import Promises
import StandIns
import Testing
import Trials

@testable import HomePages

@Suite struct ArrangedHomeTests {
  private func evening(_ order: HomeOrder = HomeOrder(), state: LockState? = nil) -> Snapshot {
    var now = at(18, 20, People.cantStopThinking, state: state)
    now.own[.homeOrder] = order
    now.facts[.sleepTracked] = Fact(true, source: .measured(nights: 7), asOf: now.now)
    let week = (-7..<0).map {
      SleepStart(now.night.adding($0, in: now.calendar), TimeOfDay(23, 42))
    }
    now.facts[.recentSleepStarts] = Fact(week, source: .measured(nights: 7), asOf: now.now)
    var trials = Trials()
    var dice = SystemRandomNumberGenerator()
    let pair = Pair(Change(.brightLights), nil)
    trials.carryOut(.start(pair), Around(now), using: &dice)
    now.own.trials = trials
    return now
  }

  private func kinds(_ page: Page) -> [String] {
    page.parts.compactMap {
      switch $0 {
      case .chart: "week"
      case .rows(let rows) where rows.map(\.id) == ["running"]: "test"
      default: nil
      }
    }
  }

  @Test func thisWeekAndTheRunningTestShow() {
    let page = home(evening())
    #expect(page.texts.contains("This week you usually fell asleep around 11:42 pm."))
    #expect(kinds(page) == ["week", "test"])
  }

  @Test func theyComeInTheOrderTheyWerePutIn() {
    let order = HomeOrder(order: [.test, .thisWeek, .lastNight, .tasks, .daytimeLock])
    #expect(kinds(home(evening(order))) == ["test", "week"])
  }

  @Test func eachCanBeHidden() {
    #expect(kinds(home(evening(HomeOrder(hidden: [.thisWeek])))) == ["test"])
    #expect(kinds(home(evening(HomeOrder(hidden: [.test])))) == ["week"])
  }

  /// The lock's time and every button stay, whatever is hidden.
  @Test func theLockAndTheWayOutAreNeverHidden() {
    let all = HomeOrder(hidden: Set(HomeOrder.Part.allCases))
    for (hour, state) in [(18, nil), (2, LockState.locked(Locked(since: moment(23, 10))))]
      as [(Int, LockState?)]
    {
      var shown = evening(state: state)
      shown.now = at(hour, 0).now
      var hidden = shown
      hidden.own[.homeOrder] = all
      #expect(home(hidden).said == home(shown).said)
      #expect(home(hidden).buttons == home(shown).buttons)
    }
  }
}

@Suite struct BeenOutsideHomeTests {
  @Test func goingOutsideTicksThatLineAndNamesTheNext() {
    var now = at(7, 0)
    #expect(home(now).said?.hasPrefix("Go outside") == true)
    now.facts[FactKey<Bool>("outside.today")] = Fact(true, source: .told, asOf: now.now)
    let page = home(now)
    #expect(page.headline?.above == "Next, last coffee by")
    #expect(page.headline?.below == "You’ve been in daylight. That line is done.")
    #expect(!page.rows.contains { $0.id == "lastCoffee" })
  }
}

@Suite struct SkippedHomeTests {
  @Test func theButtonStaysAtTheBottomAtTheLargestText() {
    #expect(home(at(18, 20, state: .skipped)).pinsMain)
    #expect(!home(at(18, 20)).pinsMain)
  }
}
