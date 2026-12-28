import Foundation
import Promises
import Testing

@testable import Messages

/// What a test, its results and the calendar make true, as the app hands it over.
enum TestsAndGaps {
  /// The day's own commands, which this package never reads.
  static let start = AppCommand.own(try! OwnCommand("day", "start"))
  static let notNow = AppCommand.own(try! OwnCommand("day", "not-now"))

  static func test(
    _ base: Snapshot, _ habit: String, _ others: [String] = ["brightLights"], at: TimeOfDay?
  )
    -> Snapshot
  {
    var now = base
    func fact<V>(_ key: FactKey<V>, _ value: V) {
      now.facts[key] = Fact(value, source: .told, asOf: base.now)
    }
    fact(.testHabit, habit)
    fact(.testHabits, others.contains(habit) ? ["lateCoffee"] + others : [habit] + others)
    fact(.testDay, 6)
    fact(.testDays, 10)
    if let at = at.flatMap({ on(base, $0) }) { fact(.testAt, at) }
    return now
  }

  /// That time on the date itself.
  private static func on(_ base: Snapshot, _ time: TimeOfDay) -> Date? {
    base.calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: base.now)
  }

  static func ready(_ base: Snapshot) -> Snapshot {
    var now = base
    now.facts[.testReady] = Fact(10, source: .told, asOf: base.now)
    return now
  }

  /// Free from 2:00 pm to 3:20 pm.
  static func gap(_ base: Snapshot) -> Snapshot {
    var now = base
    guard let from = on(base, .init(14, 0)) else { return base }
    func fact<V>(_ key: FactKey<V>, _ value: V) {
      now.facts[key] = Fact(value, source: .told, asOf: base.now)
    }
    fact(.gapsOffered, [DateInterval(start: from, duration: 3600)])
    fact(.gapsEnd, [from.addingTimeInterval(80 * 60)])
    fact(.gapStart, start)
    fact(.gapNotNow, notNow)
    return now
  }

  static func worlds(_ base: Snapshot) -> [Snapshot] {
    let timed: [(String, TimeOfDay)] = [
      ("lateCoffee", .init(14, 50)), ("brightLights", .init(22, 0)), ("lateExercise", .init(20, 0)),
    ]
    return timed.map { test(base, $0.0, at: $0.1) }
      + ["phoneInBed", "reading", "alcohol", "coolRoom"].map { test(base, $0, at: nil) }
      + [ready(base), gap(base)]
  }
}

struct TestsAndGapsTests {
  private let plain = Night(year: 2026, month: 12, day: 23)

  private func says(_ now: Snapshot) -> Message? { messenger().message(for: now)?.message }

  @Test func aCoffeeDayIsSaidInTheMorningInsteadOfThePlansLine() {
    let said = says(TestsAndGaps.test(rich(.init(11, 30)), "lateCoffee", at: .init(14, 50)))
    #expect(said?.title.text == "No coffee after 2:50 pm today")
    #expect(said?.detail?.text == "Day 6 of 10 in your coffee and lights test.")
    // Too late to change anything.
    let after = says(TestsAndGaps.test(rich(.init(15, 0)), "lateCoffee", at: .init(14, 50)))
    #expect(after?.id != "test-today")
  }

  @Test func aLightsDayIsSaidInTheEvening() {
    func at(_ time: TimeOfDay) -> String? {
      // With no free time in the way.
      var now = TestsAndGaps.test(rich(time), "brightLights", at: .init(22, 0))
      now.tonight = nil
      return says(now)?.title.text
    }
    #expect(at(.init(18, 0)) == "Dim your lights at 10:00 pm")
    #expect(at(.init(12, 0)) != "Dim your lights at 10:00 pm")
  }

  @Test func aHabitThisVersionDoesNotKnowSaysNothing() {
    #expect(says(TestsAndGaps.test(rich(.init(18, 0)), "cartwheels", at: nil))?.id != "test-today")
  }

  @Test func resultsNeverComeTheMorningAfterABadNight() {
    func id(_ time: TimeOfDay, slept: Int?) -> String? {
      var now = TestsAndGaps.ready(rich(time, slept: slept))
      now.tonight = nil
      return says(now)?.id
    }
    #expect(id(.init(11, 30), slept: 433) == "test-ready")
    for hour in [8, 11, 14, 18] { #expect(id(.init(hour, 5), slept: 250) != "test-ready") }
    // Not known is not good.
    #expect(id(.init(11, 30), slept: nil) != "test-ready")
    #expect(id(.init(13, 0), slept: nil) == "test-ready")
  }

  @Test func aTestThatRunsUntilItsClearNamesNoLastDayAndHasAnAnswer() {
    var day = TestsAndGaps.test(rich(.init(18, 0)), "brightLights", at: .init(22, 0))
    day.facts[.testDays] = nil
    let said = says(day)
    if said?.id == "test-today" {
      #expect(said?.detail?.text == "Day 6 of your coffee and lights test.")
    }
    var now = TestsAndGaps.ready(rich(.init(11, 30), slept: 433))
    now.tonight = nil
    now.facts[.testAnswered] = Fact(true, source: .told, asOf: now.now)
    #expect(says(now)?.title.text == "Your test has an answer")
    #expect(says(now)?.buttons.map(\.label.text) == ["See the answer"])
  }

  @Test func aTestIsOfferedAsACardAMonthApartThatOpensTheInvitation() {
    for offer in [Recipe.tryNoCoffee, .testOffer] {
      #expect(offer.surfaces == [.card] && offer.everyDays == 30)
      #expect(offer.opens == PageID("test-invitation"))
    }
  }

  @Test func whatThePlanSaysComesBeforeResults() {
    let now = TestsAndGaps.ready(rich(.init(12, 30)))
    #expect(says(now)?.id == "last-coffee")
  }

  @Test func aGapOffersTenMinutes() {
    var now = TestsAndGaps.gap(rich(.init(14, 40)))
    let said = says(now)
    #expect(said?.title.text == "No events until 3:20 pm")
    #expect(said?.buttons.map(\.command) == [TestsAndGaps.start, TestsAndGaps.notNow])
    // Until iPhone has said the timer may ring, the page has to ask.
    now.allowed[.alarms] = nil
    #expect(says(now)?.buttons.first?.command == .open(PageID("free-gap")))
    #expect(says(TestsAndGaps.gap(rich(.init(15, 5))))?.id != "free-gap")
  }

  @Test func noneComesAtNightOrInTheHourBeforeTheLockOrAsANotification() {
    let ids: Set = ["test-today", "test-ready", "free-gap"]
    for minutes in stride(from: 0, to: 1440, by: 10) {
      let base = rich(TimeOfDay(minutes: minutes))
      for now in TestsAndGaps.worlds(base) {
        let sent = messenger().notifications(for: now).map(\.message.message.id)
        #expect(ids.isDisjoint(with: sent))
        guard let said = says(now), ids.contains(said.id) else { continue }
        #expect((7 * 60..<(22 * 60 + 10)).contains(minutes), "\(said.id) at \(minutes)")
      }
    }
  }
}
