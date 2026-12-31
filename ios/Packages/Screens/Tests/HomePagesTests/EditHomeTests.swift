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
    var now = at(9, 0, People.cantStopThinking)
    // The morning's own line is done, and nothing is told about it any more.
    now.facts[.beenOutside] = Fact(true, source: .told, asOf: now.now)
    now.facts[.healthAnswer] = Fact(HealthAnswer.clear, source: .told, asOf: now.now)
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

  /// The line home has room for, of those that can be moved.
  private func standing(_ now: Snapshot) -> [String] {
    home(now).rows.map(\.id).filter { ["running", "daytime"].contains($0) }
  }

  /// One of the two shows, so moving the other over it changes home.
  @Test func movingALineOverTheOtherShowsThatOne() throws {
    let now = morning()
    #expect(standing(now) == ["running"])
    var state = Switches.start(.editHome, now)
    _ = Switches.tap(.move("daytimeLock", to: 0), on: .editHome, &state, now)
    var after = now
    for case .send(.own(let command)) in Switches.tap(.tap("save"), on: .editHome, &state, now) {
      after.own[.homeOrder] = try saved(command)
    }
    #expect(standing(after) == ["daytime"])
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
