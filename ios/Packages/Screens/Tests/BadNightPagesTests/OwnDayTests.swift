import Alarm
import Foundation
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import BadNightPages

/// Whose day it is comes from their hours, and a bad night lasts until they've slept.
struct OwnDayTests {
  private func offersANap(_ now: Snapshot) -> Bool {
    EveryPage(BadNight.self, at: now).steps.contains { $0 == .send(.evening(.nap(minutes: 20))) }
  }

  /// Around the clock, for everyone, whatever the lock is doing.
  @Test(arguments: People.all)
  func noNapInTheHoursTheyMeanToSleep(_ made: Person) throws {
    var person = made
    person.situation = []
    let locks: [LockState?] = [nil, .skipped, .paused(.chosen, until: nil), .broken(.accessOff)]
    var offered = 0
    for minutes in stride(from: 0, to: 24 * 60, by: 30) {
      let time = TimeOfDay(minutes: minutes)
      for lock in locks {
        let now = at(time.hour, time.minute, person, state: lock, allowed: [.alarms: true])
        guard offersANap(now) else { continue }
        offered += 1
        let night = now.night.weekday(in: now.calendar)
        let hours = try #require(now.usual?.nearest(to: night))
        for (from, to) in [(hours.lock, hours.unlock), (person.asleep, person.awake)] {
          let asleep = (to.minutes - from.minutes + 1440) % 1440
          let since = (minutes - from.minutes + 1440) % 1440
          #expect(since >= asleep, "\(person.id) \(time)")
        }
      }
    }
    #expect(offered > 0, "\(person.id)")
  }

  /// "Badly" at 8:00 am, for a number of hours after it.
  private func badly(_ hours: Double, state lock: LockState? = nil) -> Snapshot {
    var now = at(8)
    var state = BadNight.State()
    for case .send(.own(let command)) in BadNight.tap(.tap("badly"), on: .howSlept, &state, now) {
      _ = now.own.keepRoughDay(command)
    }
    let own = now.own
    let hour = (8 + Int(hours)) % 24
    let half = hours == hours.rounded() ? 0 : 30
    let then = now.now.addingTimeInterval(hours * 3600)
    now = at(hour, half, state: lock)
    now.now = then
    now.own = own
    return now
  }

  private func warns(_ now: Snapshot) -> Bool {
    BadNight.page(.howSlept, .init(), now).warnings == [warning]
  }

  @Test func theDrivingLineStaysUntilTheNextMorningsAnswer() {
    for hours in stride(from: 0.5, through: 25, by: 0.5) {
      #expect(warns(badly(hours, state: .skipped)), "\(hours) h")
    }
    #expect(!warns(badly(29)))
    var measured = badly(24)
    measured.facts[.lastNightMinutes] = Fact(
      450, source: .measured(nights: 1), asOf: measured.now)
    #expect(!warns(measured))
  }

  @Test(arguments: [(4.0, true), (24, false)])
  func onlyTheNextMorningsWellEndsIt(_ hours: Double, _ stays: Bool) {
    var now = badly(hours)
    var state = BadNight.State()
    for case .send(.own(let command)) in BadNight.tap(.tap("well"), on: .howSlept, &state, now) {
      let kept = now.own.keepRoughDay(command)
      #expect(kept)
    }
    #expect(warns(now) == stays)
  }

  /// Awake since 8:00 am in Toronto and driving home from the airport. It stays for 16 hours by any
  /// clock, then until a usual wake-up where they are, and it's gone in the end.
  @Test(arguments: [
    "Asia/Kolkata", "Europe/London", "America/Los_Angeles", "Australia/Sydney", "Pacific/Honolulu",
    "Pacific/Kiritimati",
  ])
  func theDrivingLineStaysAcrossAFlight(_ place: String) throws {
    let zone = try #require(TimeZone(identifier: place))
    let start = badly(0, state: .skipped)
    let said = start.now
    for landed in stride(from: 1.0, through: 20, by: 1) {
      var ended: Date?
      for half in 0..<(3 * 48) {
        let hours = Double(half) / 2
        var now = start
        now.now = said + hours * 3600
        if hours >= landed { now.calendar.timeZone = zone }
        if warns(now) {
          #expect(ended == nil, "\(place), \(hours) h: it came back")
        } else {
          if ended == nil { ended = now.now }
          #expect(hours > 16, "\(place), landed after \(landed) h, gone at \(hours) h")
        }
      }
      let end = try #require(ended, "\(place) keeps it for good")
      var there = start.calendar
      there.timeZone = zone
      let hour = there.component(.hour, from: end)
      #expect((7...13).contains(hour), "\(place): ends at \(hour):00")
    }
  }

  /// The nights the clocks go forward and back, by the clock on the wall and not by hours.
  @Test(arguments: [(2027, 3, 13), (2026, 10, 31)])
  func theDrivingLineStaysAcrossAClockChange(_ year: Int, _ month: Int, _ day: Int) throws {
    let person = People.losesTrack
    let night = Night(year: year, month: month, day: day)
    var now = Snapshot.standIn(person, at: .init(8), night: night.adding(-1, in: person.calendar))
    var state = BadNight.State()
    for case .send(.own(let command)) in BadNight.tap(.tap("badly"), on: .howSlept, &state, now) {
      _ = now.own.keepRoughDay(command)
    }
    let hours = try #require(now.usual?.nearest(to: night.weekday(in: now.calendar)))
    let wake = try #require(
      night.span(lock: hours.lock, unlock: hours.unlock, in: now.calendar)?.unlock)
    #expect(wake.timeIntervalSince(now.now) != 23 * 3600)
    let said = now.now
    for minutes in stride(from: 0.0, to: wake.timeIntervalSince(said) / 60, by: 15) {
      now.now = said + minutes * 60
      #expect(warns(now), "\(now.now)")
    }
    now.now = wake + 6 * 3600
    #expect(!warns(now))
  }

  /// So nothing pushes it off the screen at the largest text.
  @Test func theDrivingLineIsRightUnderTheTitle() {
    for hour in [2, 8, 13] {
      for page in EveryPage(BadNight.self, at: at(hour, 20, slept: 200)).pages {
        #expect(
          page.lead == nil
            && page.parts.first.map { part in
              if case .warning = part { true } else { false }
            } == true, "\(page.id), \(hour)")
      }
    }
  }

  /// "Skip" says nothing about sleep.
  @Test func skippingTheQuestionLeavesIt() {
    let now = badly(24)
    var state = BadNight.State()
    let steps = BadNight.tap(.tap("skip"), on: .howSlept, &state, now)
    #expect(!steps.contains { if case .send(.own) = $0 { true } else { false } })
    #expect(warns(now))
  }
}
