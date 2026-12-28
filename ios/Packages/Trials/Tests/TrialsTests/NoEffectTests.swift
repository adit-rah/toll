import Foundation
import Promises
import StandIns
import Testing

@testable import Trials

/// Made-up people for whom the change does nothing, so any "helped" or "later" is wrong.
private struct Made {
  var spread = 45.0
  var missOn = 0.15
  var missOff = 0.15
  /// Of the late nights after a day with the change, this many more are lost.
  var lateLost = 0.0
  var drift = 0.0
  /// From a day in the middle, this much later and weekends like any other night.
  var holidays = 0.0
  var planStep = 0.0
  var step = 1.0
  var effect = 0.0

  func wrong(people: Int = 1000, seed: UInt64) -> (helped: Int, later: Int) {
    var dice = Dice(seed: seed)
    var (helped, later) = (0, 0)
    for _ in 0..<people {
      let (samples, changed) = person(&dice)
      for days in stride(from: Numbers.firstLook, through: Numbers.clearDays, by: 10) {
        let on = changed.prefix(days).count { $0 }
        guard let verdict = ClearRule.look(samples, days: days, on: on) else { continue }
        if verdict.kind == .helped { helped += 1 }
        if verdict.kind == .later { later += 1 }
        break
      }
    }
    return (helped, later)
  }

  private func person(_ dice: inout Dice) -> ([ClearRule.Sample], [Bool]) {
    func chance() -> Double { Double(dice.next() >> 11) / 9_007_199_254_740_992 }
    func bell() -> Double { (-2 * log(1 - chance())).squareRoot() * cos(2 * .pi * chance()) }
    /// Heavy tails: Student's t with 5 degrees, scaled to a spread of 1.
    func odd() -> Double {
      var squares = 0.0
      for _ in 0..<5 { squares += pow(bell(), 2) }
      return bell() / (squares / 5).squareRoot() / (5.0 / 3).squareRoot()
    }
    let firstWeekday = Int(dice.next() % 7)
    let changeAt = 25 + Int(dice.next() % 40)
    var order: [Bool] = []
    let block = [true, true, false, false]
    while order.count < Numbers.clearDays { order += block.shuffled(using: &dice) }
    var noise = odd()
    var out: [ClearRule.Sample] = []
    for day in 0..<Numbers.clearDays {
      noise = 0.2 * noise + (0.96).squareRoot() * odd()
      let on = order[day]
      let weekend = (day + firstWeekday) % 7 >= 5
      let onHoliday = holidays != 0 && day >= changeAt
      var at = 690 - (on ? effect : 0) + spread * noise + (weekend && !onHoliday ? 45 : 0)
      at += drift * Double(day) / 89 + (onHoliday ? holidays : 0)
      at -= day >= changeAt ? planStep : 0
      at = (at / step).rounded() * step
      if chance() < (on ? missOn : missOff) { continue }
      if on, at > 735, chance() < lateLost { continue }
      out.append(.init(day: day, on: on, weekend: weekend, asleep: at))
    }
    return (out, order)
  }
}

@Suite struct NoEffectTests {
  /// In a thousand, no more than 20 are told it helped.
  @Test(arguments: [
    ("as expected", Made()), ("more missing with the change", Made(missOn: 0.4, missOff: 0.05)),
    ("an hour of drift", Made(drift: 60)), ("holidays from shift work", Made(holidays: 120)),
    ("half hours", Made(step: 30)), ("half hours, regular", Made(spread: 15, step: 30)),
    ("all the same", Made(spread: 0)), ("the lock moves", Made(planStep: 30)),
  ])
  fileprivate func rarelyToldItHelped(_ name: String, _ made: Made) {
    #expect(made.wrong(seed: 11).helped <= 20, "\(name)")
  }

  /// Which nights are lost depends both on the day and on how late they were.
  @Test func lateNightsLostAfterTheChangeFoolIt() {
    withKnownIssue {
      #expect(Made(lateLost: 0.5).wrong(seed: 11).helped <= 20)
    }
  }

  @Test func realEffectsAreStillFound() {
    #expect(Made(effect: 45).wrong(seed: 11).helped >= 950)
  }
}
