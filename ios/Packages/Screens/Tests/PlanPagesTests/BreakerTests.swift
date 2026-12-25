import Foundation
import PlanEngine
import Promises
import StandIns
import Testing
import Words

@testable import PlanPages

extension Phone {
  /// Tonight's moment for a line, as a clock time: when the app locks or reminds.
  fileprivate func tonights(_ kind: PlanLineKind) -> TimeOfDay? {
    snapshot.tonight?.lines.first { $0.line.kind == kind }.map { snapshot.timeOfDay($0.at) }
  }

  /// The plan's row for a line says when it happens tonight, as its time or under its name. A row
  /// that gives no time says nothing wrong.
  fileprivate func saysTonights(_ kind: PlanLineKind) -> Bool {
    open(.yourPlan)
    guard let row = drawn.rows.first(where: { $0.id == kind.rawValue }), let time = tonights(kind)
    else { return true }
    if row.time == nil { return true }
    let said = [row.time?.text, row.detail?.text].compactMap { $0 }.joined(separator: " ").plain
    return said.contains(Format.time(time).plain)
  }
}

@Suite struct PageAndAppTests {
  /// A Monday.
  @Test func onAWeeknightEveryRowSaysWhenItHappens() async {
    for person in People.all {
      let phone = await Phone(person)
      phone.at(1, 13)
      for line in phone.planner.plan(at: phone.now)?.lines ?? [] {
        #expect(phone.saysTonights(line.kind), "\(person.id) \(line.kind)")
      }
    }
  }

  /// A Friday, for the two whose weekends run later.
  @Test func onAFridayEveryRowSaysWhenItHappens() async {
    for person in [People.weekendShifter, People.nightOwl] {
      let phone = await Phone(person)
      phone.at(5, 13)
      for line in phone.planner.plan(at: phone.now)?.lines ?? [] {
        #expect(
          phone.saysTonights(line.kind),
          "\(person.id) \(line.kind) is at \(String(describing: phone.tonights(line.kind)))")
      }
    }
  }

  @Test func withTonightsLockMovedLaterTheRowsSayTheNewTimes() async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 20)
    _ = await phone.lock.send(
      .lockLater(phone.now.addingTimeInterval(4 * 3600 + 600)), at: phone.now)
    #expect(phone.tonights(.lock) == TimeOfDay(0, 10))
    for kind in [PlanLineKind.lock, .dimLights, .reminder] {
      #expect(phone.saysTonights(kind), "\(kind) is at \(String(describing: phone.tonights(kind)))")
    }
  }

  /// The lock is moved in front of a time set by hand. The page has to ask for a new one.
  @Test func aHandSetTimeTheLockHasPassedIsAskedAbout() async throws {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 13)
    phone.open(.change(.dimLights))
    await phone.put(.time("time", TimeOfDay(23, 0)))
    await phone.tap("save")
    var hours = try #require(phone.lock.usual())
    for (day, held) in hours.byWeekday {
      hours.byWeekday[day] = .init(lock: TimeOfDay(22, 30), unlock: held.unlock)
    }
    _ = await phone.lock.send(.setUsual(hours), at: phone.now)
    phone.at(2, 13)
    phone.open(.why(.dimLights))
    let said = (phone.drawn.everything).joined(separator: " ")
    #expect(said.contains("before the lock"), "\(said)")
  }

  @Test func aHandSetTimeOutlivesARestartAndNewNights() async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 13)
    phone.open(.change(.dimLights))
    await phone.put(.time("time", TimeOfDay(22, 0)))
    await phone.tap("save")
    for day in 2...29 {
      phone.at(day, 13)
      let held = phone.calendar
      let again = Planner(store: phone.store, lock: phone.lock, calendar: { held })
      again.read(
        nights: [
          SleepDay(
            asleep: phone.now.addingTimeInterval(-12 * 3600),
            wake: phone.now.addingTimeInterval(-6 * 3600), zone: held.timeZone.identifier,
            from: .sleep)
        ], at: phone.now)
      #expect(again.plan(at: phone.now)?.line(.dimLights)?.time == TimeOfDay(22, 0), "day \(day)")
    }
  }
}

@Suite struct SoFarBreakerTests {
  /// "Undo" after a new time: nothing was ever taken out, and the history mustn't say so.
  @Test func undoingATimeDoesNotSayTheLineWasTakenOut() async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 13)
    phone.open(.change(.dimLights))
    await phone.put(.time("time", TimeOfDay(22, 0)))
    await phone.tap("save")
    await phone.tap("undo")
    phone.open(.planSoFar)
    #expect(!phone.drawn.rowLines.contains { $0.contains("Taken out") }, "\(phone.drawn.rowLines)")
  }
}
