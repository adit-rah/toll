import Foundation
import Pages
import Promises
import StandIns
import Testing
import Trials

@testable import HomePages

/// What someone chose under "What Tonight shows".
@Suite struct ArrangedHomeTests {
  private func afternoon(_ order: HomeOrder, state: LockState? = nil) -> Snapshot {
    var now = at(14, 0, People.cantStopThinking, state: state)
    now.own[.homeOrder] = order
    now.facts[.healthAnswer] = Fact(HealthAnswer.clear, source: .told, asOf: now.now)
    let week = (-7..<0).map {
      SleepStart(now.night.adding($0, in: now.calendar), TimeOfDay(23, 42))
    }
    now.facts[.recentSleepStarts] = Fact(week, source: .measured(nights: 7), asOf: now.now)
    var trials = Trials()
    var dice = SystemRandomNumberGenerator()
    trials.carryOut(.start(Pair(Change(.brightLights), nil)), Around(now), using: &dice)
    now.own.trials = trials
    now.daytime = [
      DaytimeLock(
        id: UUID(), name: "Study", weekdays: [2, 3, 4, 5, 6], from: .init(9, 0),
        to: .init(17, 0))
    ]
    return now
  }

  private func standing(_ order: HomeOrder) -> [String] {
    home(afternoon(order)).rows.map(\.id).filter { ["running", "daytime"].contains($0) }
  }

  @Test func oneStandingLineShowsTheFirstInTheirOrder() {
    #expect(standing(HomeOrder(order: [.test, .daytimeLock], hidden: [])) == ["running"])
    #expect(standing(HomeOrder(order: [.daytimeLock, .test], hidden: [])) == ["daytime"])
  }

  @Test func eachCanBeHidden() {
    #expect(standing(HomeOrder(hidden: [.test])) == ["daytime"])
    #expect(standing(HomeOrder(hidden: [.daytimeLock])) == ["running"])
    #expect(standing(HomeOrder(hidden: [.test, .daytimeLock])) == [])
    let tasks = { (hidden: Set<HomeOrder.Part>) in
      home(afternoon(HomeOrder(hidden: hidden))).rows.contains { $0.id == "tomorrowsTasks" }
    }
    #expect(tasks([]) && !tasks([.tasks]))
  }

  /// The week is on the Sleep tab. A choice saved about it here changes nothing else.
  @Test func aChoiceAboutTheWeekLosesNothingElse() {
    let parts: [HomeOrder.Part] = [.lastNight, .test, .tasks, .daytimeLock]
    let without = home(afternoon(HomeOrder(order: parts, hidden: [])))
    for place in 0...parts.count {
      var order = parts
      order.insert(.thisWeek, at: place)
      #expect(home(afternoon(HomeOrder(order: order, hidden: []))) == without)
      #expect(home(afternoon(HomeOrder(order: order, hidden: [.thisWeek]))) == without)
    }
  }

  /// The lock's time and every button stay, whatever is hidden.
  @Test func theLockAndTheWayOutAreNeverHidden() {
    let all = HomeOrder(hidden: Set(HomeOrder.Part.allCases))
    for (hour, state) in [(18, nil), (2, LockState.locked(Locked(since: moment(23, 10))))]
      as [(Int, LockState?)]
    {
      var shown = afternoon(HomeOrder(), state: state)
      shown.now = at(hour, 0).now
      var hidden = shown
      hidden.own[.homeOrder] = all
      #expect(home(hidden).said == home(shown).said)
      #expect(home(hidden).buttons == home(shown).buttons)
      #expect(home(hidden).choiceIDs == home(shown).choiceIDs)
    }
  }
}

@Suite struct BeenOutsideHomeTests {
  @Test func goingOutsideTakesThatLineAwayAndSaysSo() {
    var now = at(7, 0)
    #expect(home(now).rowLines.first == "7:30 am Go outside")
    #expect(home(now).buttons == ["I’m outside"])
    now.facts[FactKey<Bool>("outside.today")] = Fact(true, source: .told, asOf: now.now)
    let page = home(now)
    #expect(page.rowLines.first == "2:50 pm Last coffee")
    #expect(page.texts == ["You’ve been in daylight. That line is done."])
    #expect(page.buttons == [])
  }
}

@Suite struct SkippedHomeTests {
  @Test func theButtonStaysAtTheBottomAtTheLargestText() {
    #expect(home(at(18, 20, state: .skipped)).pinsMain)
    #expect(!home(at(18, 20)).pinsMain)
  }
}
