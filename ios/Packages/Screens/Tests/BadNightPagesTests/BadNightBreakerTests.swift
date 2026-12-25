import Alarm
import Foundation
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import BadNightPages

/// The day after a bad night, at its edges. Each test states a promise, and fails while it doesn't hold,
/// but for the one marked held.
struct BadNightBreakerTests {
  private func rows(_ now: Snapshot) -> [String] {
    BadNight.today(now).map { "\($0.id) \($0.time?.text.replacing("\u{a0}", with: " ") ?? "")" }
  }

  /// A nap late in the day takes sleep from the night. This person falls asleep at 11:40 pm.
  @Test(arguments: [17, 19, 21, 22])
  func noNapIsOfferedInTheEvening(_ hour: Int) {
    let now = at(hour, 45, allowed: [.alarms: true])
    let page = BadNight.page(.nap, .init(), now)
    #expect(page.title?.text != "Take a 20\u{2011}minute nap?", "at \(hour):45")
    let naps = EveryPage(BadNight.self, at: now).steps.contains {
      $0 == .send(.evening(.nap(minutes: 20)))
    }
    #expect(!naps)
  }

  /// The plan keeps the number from someone whose sleep times stay hidden, and says only that it was a
  /// very short night. The line about driving is for them too.
  @Test(arguments: [Situation.troubleSleeping, .healthCaution, .justTheLock, .newBaby])
  func theDrivingLineIsThereWithoutANumber(_ situation: Situation) {
    var now = at(8)
    now.situation = [situation, .veryShortNight]
    for page in EveryPage(BadNight.self, at: now).pages {
      #expect(page.warnings == [warning], "\(page.id)")
    }
  }

  /// Up at 6:40 am with "I'm up", 20 minutes before the usual time, and "Badly" is tapped.
  @Test func upBeforeTheUsualTimeTheDayIsStillAhead() {
    let after = rows(at(7, 5, state: .open)).filter { !$0.hasPrefix("lock") }
    #expect(rows(at(6, 40, state: .open)).filter { !$0.hasPrefix("lock") } == after)
  }

  /// Someone who has their last coffee at 11:00 am.
  @Test func aLastCoffeeBeforeNoonIsNotMovedLater() {
    var now = at(8)
    let line = PlanLine(.lastCoffee, at: .init(11), reason: .theyChose, byHand: true)
    now.plan = Plan(lines: [line], from: .typed)
    #expect(rows(now).filter { $0.hasPrefix("coffee") } == ["coffee 11:00 am"])
  }

  /// Someone who sleeps from 9:00 am and gets up at 4:00 pm says "Badly" at 4:30 pm. At 12:30 am
  /// they're still up after the same night.
  @Test func theDrivingLineLastsUntilTheySleepAgain() {
    var now = at(16, 30)
    now.usual = UsualHours(every: .init(lock: .init(9), unlock: .init(16)))
    now.lock = LockStatus(.open, span: nil, apps: 6, unlocksLeft: 3, version: 1)
    var state = BadNight.State()
    for case .send(.own(let command)) in BadNight.tap(.tap("badly"), on: .howSlept, &state, now) {
      _ = now.own.keepRoughDay(command)
    }
    now.now += 3600
    #expect(BadNight.page(.nap, .init(), now).warnings == [warning])
    #expect(BadNight.page(.howSlept, .init(), now).warnings == [warning])
    now.now += 7 * 3600
    #expect(BadNight.page(.howSlept, .init(), now).warnings == [warning])
  }

  /// Held: every hour of the day, for people who sleep at any hour. Nothing on the list is past, or
  /// while apps are locked.
  @Test(arguments: 0..<24)
  func todaysTimesAreToday(_ lockHour: Int) {
    var wrong: Set<String> = []
    for hour in 0..<24 {
      var now = at(hour, 5)
      let hours = UsualHours.Hours(
        lock: .init(lockHour, 10), unlock: TimeOfDay(lockHour, 10).adding(470))
      now.usual = UsualHours(every: hours)
      let spans = [-1, 0, 1].compactMap {
        now.night.adding($0, in: now.calendar)
          .span(lock: hours.lock, unlock: hours.unlock, in: now.calendar)
      }
      guard let next = spans.first(where: { $0.unlock > now.now }), now.now < next.lock else {
        continue
      }
      now.lock = LockStatus(.open, span: next, apps: 6, unlocksLeft: 3, version: 1)
      for row in BadNight.today(now) where row.id != "lock" {
        let after = (0..<1440).first { minutes in
          row.time?.text
            == Phrase(
              Format.time(now.now.addingTimeInterval(Double(minutes) * 60), in: now.calendar)
            ).text
        }
        let at = now.now.addingTimeInterval(Double(after ?? 5000) * 60)
        if at >= next.lock {
          wrong.insert("\(row.id) \(row.time?.text ?? "") up at \(hours.unlock)")
        }
      }
    }
    #expect(wrong == [])
  }
}
