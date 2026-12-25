import Foundation
import Promises
import StandIns

/// One made-up person and the first evening of their 60 days. The same number always gives the same
/// life, so a failure can be run again.
public struct Life: Sendable {
  public let number: Int
  public let person: Person
  public let start: Night

  public var name: String { "life \(number) (\(person.id))" }

  public init(number: Int) {
    var dice = Dice(seed: UInt64(number))
    self.number = number
    // Half the lives cross the clocks going forward, half going back, north and south of the equator.
    start =
      number.isMultiple(of: 2)
      ? Night(year: 2027, month: 2, day: 20) : Night(year: 2026, month: 9, day: 25)
    var person = People.all[number % People.all.count]
    if number >= People.all.count {
      person.asleep = person.asleep.adding(dice.roll(241) - 120)
      person.awake = person.awake.adding(dice.roll(181) - 90)
      person.weekendLater = dice.roll(4) == 0 ? 30 * dice.roll(6) : 0
      person.spread = 5 + dice.roll(120)
      person.timeZone = dice.pick(Life.zones)
      person.drinksCoffeeLate = dice.chance(300)
      person.needsAnAlarm = dice.chance(500)
      person.friends = dice.roll(8)
      if dice.chance(150) { person.situation.formUnion(dice.pick(Life.situations)) }
    }
    // Some have answered the health question with a yes. No dice, so the rest of a life is as before.
    if number % 7 == 3 { person.situation.insert(.healthCaution) }
    self.person = person
  }

  static let zones = [
    "America/Toronto", "America/Vancouver", "America/Halifax", "America/St_Johns",
    "Europe/London", "Asia/Kolkata", "Asia/Kathmandu", "Asia/Tokyo", "Australia/Sydney",
    "Australia/Lord_Howe", "Pacific/Chatham", "America/Havana",
  ]

  static let situations: [Situation] = [
    .justTheLock, .troubleSleeping, .shifts, .newBaby, .ill, .away, .hardTime,
  ]
}

extension Dice {
  /// 0 up to, not including, `sides`.
  mutating func roll(_ sides: Int) -> Int { Int(next() % UInt64(max(1, sides))) }
  mutating func chance(_ inAThousand: Int) -> Bool { roll(1000) < inAThousand }
  mutating func pick<T>(_ items: [T]) -> T { items[roll(items.count)] }
}
