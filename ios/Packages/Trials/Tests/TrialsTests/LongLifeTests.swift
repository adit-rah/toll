import Foundation
import Promises
import Testing

@testable import Trials

private func started() -> Life {
  var life = Life()
  life.send(.startUntilClear(Change(.lateCoffee, at: .init(14, 50))))
  return life
}

private func morning(_ life: inout Life, _ day: Int, at: TimeOfDay = .init(10, 0)) {
  life.be(day, at)
  life.around.sleeps = (max(1, day - 14)..<max(1, day)).map {
    life.sleep($0, TimeOfDay(23, 0).adding(($0 * 137) % 301 - 150))
  }
  life.trials.look(at: life.around)
}

@Suite struct LongLifeTests {
  @Test func lookingTwiceChangesNothing() {
    var life = started()
    for day in 1...60 {
      morning(&life, day)
      let once = life.trials
      morning(&life, day, at: .init(23, 0))
      morning(&life, day, at: .init(10, 0))
      #expect(life.trials == once)
    }
  }

  @Test func aClockSetBackTakesNothingBackAndAddsNoLook() {
    var life = started()
    for day in 1...45 { morning(&life, day) }
    let (looked, count) = (life.trials.all.last?.until?.looked, life.trials.all.last?.sleeps.count)
    morning(&life, 12)
    #expect(life.trials.all.last?.until?.looked == looked)
    #expect(life.trials.all.last?.sleeps.count == count)
    morning(&life, 46)
    #expect(life.trials.all.last?.until?.verdict == nil)
  }

  @Test(arguments: ["Pacific/Kiritimati", "Pacific/Pago_Pago", "Asia/Kolkata"])
  func anotherTimeZoneKeepsTheSameDays(zone: String) throws {
    var life = started()
    for day in 1...10 { morning(&life, day) }
    life.around.calendar.timeZone = try #require(TimeZone(identifier: zone))
    for day in 11...25 { morning(&life, day) }
    let trial = try #require(life.trials.all.last)
    #expect(Set(trial.sleeps.map(\.night)).count == trial.sleeps.count)
    #expect(trial.sleeps.count == 24)
    #expect(trial.until?.looked == 20)
  }

  @Test func aSecondIsNotStartedOverOne() {
    var life = started()
    life.send(.startUntilClear(Change(.brightLights, at: .init(22, 0))))
    life.start()
    #expect(life.trials.all.count == 1)
  }

  /// Years of carrying the file about: no test stays open, and a morning stays quick.
  @Test func fiveThousandDays() {
    var life = started()
    for day in 1...200 { morning(&life, day) }
    morning(&life, 5000)
    #expect(life.trials.running(life.around) == nil)
    #expect(life.trials.all.last?.sleeps.count ?? 0 <= Numbers.clearDays)
  }

  @Test func aLookAtNinetyNightsIsQuick() {
    var life = started()
    for day in 1...89 { morning(&life, day) }
    life.be(91)
    let taken = ContinuousClock().measure { life.trials.look(at: life.around) }
    #expect(taken < .milliseconds(250))
  }

  @Test(arguments: [0, 3, 11, 12, 40])
  func aTenDayTestIsReadAsItWasAtEveryStage(day: Int) throws {
    var life = Life()
    life.start()
    if day > 0 { life.live(to: day) }
    let written = try JSONEncoder().encode(life.trials)
    #expect(String(data: written, encoding: .utf8)?.contains("until") == false)
    var read = try JSONDecoder().decode(Trials.self, from: written)
    #expect(read == life.trials)
    read.delete(nil, in: life.calendar)
    #expect(read == life.trials)
  }
}
