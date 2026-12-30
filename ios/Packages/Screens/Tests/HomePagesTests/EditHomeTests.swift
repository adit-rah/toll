import Foundation
import Pages
import Promises
import SettingsPages
import StandIns
import Testing
import Trials

@testable import HomePages

/// "Edit home screen" and home itself, on a morning when every part has something to show.
@Suite struct EditHomeTests {
  private func morning() -> Snapshot {
    var now = at(8, 0, People.cantStopThinking)
    now.facts[.healthAnswer] = Fact(HealthAnswer.clear, source: .told, asOf: now.now)
    now.facts[.sleepTracked] = Fact(true, source: .measured(nights: 7), asOf: now.now)
    let week = (-7..<0).map {
      SleepStart(now.night.adding($0, in: now.calendar), TimeOfDay(23, 42))
    }
    now.facts[.recentSleepStarts] = Fact(week, source: .measured(nights: 7), asOf: now.now)
    var trials = Trials()
    var dice = SystemRandomNumberGenerator()
    trials.carryOut(.start(Pair(Change(.brightLights), nil)), Around(now), using: &dice)
    now.own.trials = trials
    let yesterday = Snapshot.tonightsNight(at: now.now, usual: now.usual, calendar: now.calendar)
      .adding(-1, in: now.calendar)
    now.tasks = [TomorrowsTask(id: UUID(), text: "Post the letter", night: yesterday)]
    now.daytime = [
      DaytimeLock(
        id: UUID(), name: "Study", weekdays: [1, 2, 3, 4, 5, 6, 7], from: .init(9, 0),
        to: .init(17, 0))
    ]
    now.own[.homeOrder] = HomeOrder(hidden: [])
    return now
  }

  private func edit(_ now: Snapshot) -> [Row] {
    Switches.page(.editHome, Switches.start(.editHome, now), now).rows
  }

  /// What home shows, in order, for the parts that can be moved.
  private func parts(_ now: Snapshot) -> [String] {
    home(now).parts.compactMap {
      switch $0 {
      case .chart: "week"
      case .rows(let rows) where rows.map(\.id) == ["running"]: "test"
      case .rows(let rows) where rows.allSatisfy { $0.id.hasPrefix("task.") }: "tasks"
      case .card(let card) where card.opens == "daytime": "daytime"
      default: nil
      }
    }
  }

  @Test func everyRowWithAHandleMovesSomethingOnHome() throws {
    let now = morning()
    let movable = edit(now).filter { $0.mark == .handle }
    #expect(movable.map(\.id) == ["thisWeek", "test", "tasks", "daytimeLock"])
    for (index, row) in movable.enumerated() {
      var state = Switches.start(.editHome, now)
      let to = index == 0 ? movable.count - 1 : 0
      _ = Switches.tap(.move(row.id, to: to), on: .editHome, &state, now)
      var after = now
      for case .send(.own(let command)) in Switches.tap(
        .tap("save"), on: .editHome, &state, now)
      {
        after.own[.homeOrder] = try saved(command)
      }
      #expect(parts(after) != parts(now), "\(row.id) has a handle and moving it changes nothing")
    }
  }

  private func saved(_ command: OwnCommand) throws -> HomeOrder {
    let asked = command.read(as: SettingsCommand.self, for: SettingsCommand.part)
    guard case .home(let order) = try #require(asked) else { return HomeOrder() }
    return order
  }

  /// Last night is the headline, so it can only be hidden or shown.
  @Test func lastNightHasNoHandleAndCanStillBeHidden() {
    var now = morning()
    now.facts[.lastNightMinutes] = Fact(433, source: .measured(nights: 7), asOf: now.now)
    let row = edit(now).first { $0.id == "lastNight" }
    #expect(row != nil && row?.mark == .fixed)
    var hidden = now
    hidden.own[.homeOrder] = HomeOrder(hidden: [.lastNight])
    #expect(home(hidden).said != home(now).said)
  }
}
