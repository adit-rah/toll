import Foundation
import Promises
import StandIns
import Testing
import Words

@testable import PlanPages

extension Phone {
  /// The clock time a row of "Your plan" gives.
  fileprivate func rowTime(_ kind: PlanLineKind) -> String? {
    open(.yourPlan)
    return drawn.rows.first { $0.id == kind.rawValue }?.time?.text.plain
  }

  fileprivate func later(days: Set<Int>) async {
    guard var hours = lock.usual() else { return }
    for day in hours.byWeekday.keys {
      hours.byWeekday[day] = .init(
        lock: days.contains(day) ? TimeOfDay(23, 45) : TimeOfDay(22, 30),
        unlock: TimeOfDay(7, 0))
    }
    _ = await lock.send(.setUsual(hours), at: now)
  }
}

@Suite struct TonightTests {
  /// 1 December is a Monday. Someone whose free mornings are Friday and Saturday locks late on
  /// Thursday and Friday nights.
  @Test func aWeekendThatBeginsOnAnotherDayIsFollowed() async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 13)
    await phone.later(days: [5, 6])
    phone.at(4, 13)
    #expect(phone.rowTime(.lock) == Format.time(TimeOfDay(23, 45)).plain)
    phone.open(.why(.lock))
    #expect(phone.drawn.title?.text.plain.contains("11:45") == true)
  }

  @Test func theNightAWeekendEndsGoesBackToTheWeekTime() async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 13)
    await phone.later(days: [6, 7])
    phone.at(7, 13)
    #expect(phone.rowTime(.lock) == Format.time(TimeOfDay(22, 30)).plain)
  }

  /// On Sunday morning the night just gone was a weekend one. The lock ahead isn't.
  @Test func theMorningAfterAWeekendSaysTheLockThatComesNext() async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 13)
    await phone.later(days: [6, 7])
    phone.at(7, 9)
    #expect(phone.rowTime(.lock) == Format.time(TimeOfDay(22, 30)).plain)
  }

  @Test func aTimeTheLockHasPassedIsKeptOnceAsked() async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 13)
    phone.open(.change(.dimLights))
    await phone.put(.time("time", TimeOfDay(23, 0)))
    await phone.tap("save")
    await phone.later(days: [])
    phone.at(2, 13)
    #expect(phone.rowTime(.dimLights) == Format.time(TimeOfDay(23, 0)).plain)
    phone.open(.why(.dimLights))
    #expect(phone.drawn.main?.id == "keep")
    #expect(phone.drawn.others.map(\.id) == ["take-out", "change"])
    await phone.tap("keep")
    #expect(phone.drawn.main == nil)
    #expect(phone.line(.dimLights)?.time == TimeOfDay(23, 0))
    phone.open(.yourPlan)
    #expect(
      !phone.drawn.rowLines.contains { $0.contains("before the lock") && $0.contains("Choose") })
  }
}
