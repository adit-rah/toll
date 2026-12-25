import Foundation
import Promises
import StandIns
import Testing

@testable import Alarm

/// Made-up months: changed times, flights, dead batteries, lost alarms, permission taken away. Each
/// morning is judged by the last thing a page said.
struct LivesTests {
  static let zones = ["America/Toronto", "Europe/London", "Asia/Kolkata", "America/Los_Angeles"]

  @Test(arguments: 0..<150)
  func everyMorningRingsAsThePageSaid(_ seed: UInt64) async {
    var dice = Dice(seed: seed)
    let phone = FakePhone()
    let alarms = Alarms(phone)
    var person = People.losesTrack
    var wake: TimeOfDay? = .init(7)
    var weekend: TimeOfDay?
    var choices = AlarmChoices()
    let starts = [moment(10, 12, 3, month: 2, year: 2027), moment(20, 12, 3, month: 10)]
    var at = starts[Int(seed % 2)]
    var said = NextAlarm.unknown
    func roll(_ one: Int) -> Bool { Int.random(in: 0..<one, using: &dice) == 0 }

    for _ in 0..<(40 * 4) {
      let next = at + 6 * 3600
      let off = roll(20)
      let rang = await phone.pass(at, to: next, in: person.calendar, off: off)
      if case .on(let ring) = said, ring <= next, ring > at, !off {
        #expect(rang.first == ring, "seed \(seed)")
      }
      if said == .noAlarm { #expect(rang == [], "seed \(seed)") }
      let mornings = Dictionary(grouping: rang) { person.calendar.startOfDay(for: $0) }
      #expect(mornings.values.allSatisfy { $0.count == 1 }, "seed \(seed): \(rang)")
      at = next
      if roll(3) { continue }

      if roll(12) { wake = roll(5) ? nil : TimeOfDay(5 + Int.random(in: 0..<4, using: &dice), 30) }
      if roll(12) { weekend = roll(3) ? nil : TimeOfDay(8, 15) }
      if roll(12) { choices.weekend = roll(2) ? nil : TimeOfDay(9) }
      if roll(8) {
        let night = Night(containing: at, in: person.calendar)
        choices.once = .init(night, roll(3) ? nil : TimeOfDay(10, 45))
      }
      if roll(25) { person.timeZone = Self.zones.randomElement(using: &dice) ?? person.timeZone }
      if roll(25) { await phone.loseEverything() }
      if roll(25) { await phone.allow(false) } else if roll(3) { await phone.allow(true) }
      let now = snapshot(at, wake: wake, weekend: weekend, person: person, choices: choices)
      let held = await alarms.update(for: now)
      said = now.knowing(held).nextAlarm
      if case .setYourOwn = said { #expect(await phone.isAllowed() != true, "seed \(seed)") }
    }
  }
}
