import Alarm
import Foundation
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import BadNightPages

/// How long a bad night lasts, for everyone, on every day of the week. Each test states a promise, and
/// fails while it doesn't hold.
struct RoughDayBreakerTests {
  private func moved(_ now: Snapshot, to date: Date) -> Snapshot {
    var now = now
    now.now = date
    return now
  }

  private func say(_ what: String, _ now: inout Snapshot) {
    var state = BadNight.State()
    for case .send(.own(let command)) in BadNight.tap(.tap(what), on: .howSlept, &state, now) {
      _ = now.own.keepRoughDay(command)
    }
  }

  private func warns(_ now: Snapshot) -> Bool {
    BadNight.page(.howSlept, .init(), now).warnings == [warning]
  }

  /// Said at any hour they're up, it holds until they next usually wake up, and is gone 2 days on.
  @Test(arguments: People.all)
  func badlyLastsUntilTheNextUsualWakeUp(_ person: Person) throws {
    let base = at(12, 0, person, state: .skipped)
    var tried = 0
    for hour in 0..<(7 * 24) {
      var now = moved(base, to: base.now.addingTimeInterval(Double(hour) * 3600))
      // Somebody who's usually had enough sleep tells it for themselves.
      now.facts[.fallsAsleepInDay] = nil
      guard let up = BadNight.lastUp(now), up.wake <= now.now else { continue }
      tried += 1
      let said = now.now
      say("badly", &now)
      let following = up.night.adding(1, in: now.calendar)
      let hours = try #require(now.usual?.nearest(to: following.weekday(in: now.calendar)))
      let next = try #require(
        following.span(lock: hours.lock, unlock: hours.unlock, in: now.calendar)
      ).unlock
      var later = said
      while later < next {
        #expect(warns(moved(now, to: later)), "\(person.id): said \(said), missing \(later)")
        later += 5400
      }
      #expect(!warns(moved(now, to: said + 2 * 86_400 + 3600)), "\(person.id): said \(said)")
    }
    #expect(tried > 0)
  }

  /// A nap on offer is after their own waking and at least 20 minutes before their lock, all week.
  @Test(arguments: People.all)
  func napsStayInTheirOwnDayAllWeek(_ made: Person) throws {
    var person = made
    person.situation = []
    let base = at(12, 0, person, state: .skipped, allowed: [.alarms: true])
    for hour in 0..<(7 * 24) {
      let now = moved(base, to: base.now.addingTimeInterval(Double(hour) * 3600))
      let offered = EveryPage(BadNight.self, at: now).steps.contains {
        $0 == .send(.evening(.nap(minutes: 20)))
      }
      guard offered else { continue }
      for offset in -1...1 {
        let night = now.night.adding(offset, in: now.calendar)
        guard let hours = now.usual?.nearest(to: night.weekday(in: now.calendar)),
          let span = night.span(lock: hours.lock, unlock: hours.unlock, in: now.calendar)
        else { continue }
        let end = now.now + 1200
        #expect(end <= span.lock || now.now >= span.unlock, "\(person.id) \(now.now)")
      }
    }
  }

  /// "Show on Home Screen" is about the same bad night, so "Well" the next morning still ends it.
  @Test func wellTheNextMorningEndsItAfterTheHomeScreenTap() {
    var now = at(8, state: .skipped)
    say("badly", &now)
    now = moved(now, to: now.now + 12 * 3600)
    var state = BadNight.State()
    for case .send(.own(let command)) in BadNight.tap(
      .tap("home-screen"), on: .planForToday, &state, now)
    { _ = now.own.keepRoughDay(command) }
    now = moved(now, to: now.now + 12 * 3600)
    #expect(warns(now))
    say("well", &now)
    #expect(!warns(now))
  }
}
