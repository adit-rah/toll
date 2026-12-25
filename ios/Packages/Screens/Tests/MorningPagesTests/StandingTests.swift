import Alarm
import Foundation
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import MorningPages

/// "Alarm on" only when iPhone holds it, and otherwise the time to set one's own for.
struct StandingTests {
  @Test func onReadsWithItsTimes() {
    let every = at(9, alarm: .init(7), weekend: .init(7))
    #expect(
      read(.alarmSet, every) == ["Alarm on", "7:00 am every day", "OK", "Choose a wake-up time"])
    let weekends = at(9, alarm: .init(7), weekend: .init(8))
    #expect(read(.alarmSet, weekends)[1] == "7:00 am, or 8:00 am on weekends")
  }

  @Test func aSaturdayOfItsOwnIsSaidAlone() {
    var now = at(18, on: friday, alarm: .init(7), weekend: .init(8), holds: false)
    now.own[.alarm]?.once = .init(friday, .init(7))
    let ring = friday.date(at: .init(7), in: now.calendar) ?? .distantPast
    now.facts[.alarmsHeld] = Fact(.init(rings: [ring]), source: .told, asOf: now.now)
    #expect(read(.alarmSet, now).prefix(2) == ["Alarm on", "7:00 am"])
  }

  @Test func refusedOrLostItSaysToSetOnesOwn() {
    let title = "Set your own alarm for 7:00 am."
    let off = at(9, alarm: .init(7), allowed: false)
    #expect(
      read(.alarmSet, off) == [
        title, "Alarms are turned off for \(AppName.current.text) in Settings.", "Open Settings",
        "OK",
      ])
    var gone = at(9, alarm: .init(7), holds: false)
    gone.facts[.alarmsHeld] = Fact(
      .init(rings: [], trouble: .notSet), source: .told, asOf: gone.now)
    #expect(
      read(.alarmSet, gone)
        == [title, "iPhone didn’t set this one.", "OK", "Choose a wake-up time"])
    let unasked = at(9, alarm: .init(7), allowed: nil, holds: false)
    #expect(read(.alarmSet, unasked)[0] == title)
    #expect(read(.alarmSet, unasked).suffix(2) == ["Allow", "OK"])
    // The page where they choose says it first.
    for now in [off, gone, unasked] {
      #expect(read(.alarmTime, now)[1].hasPrefix(title))
    }
  }

  /// The alarm iPhone holds is for the old time, or for the time zone they left.
  @Test func anAlarmForAnotherTimeIsNotThisOne() {
    var moved = at(9, alarm: .init(7))
    let line = PlanLine(.alarm, at: .init(6, 30), reason: .theyChose)
    moved.plan = Plan(lines: [line], from: .typed)
    #expect(read(.alarmSet, moved)[0] == "Set your own alarm for 6:30 am.")
    var flown = at(9, alarm: .init(7))
    var calendar = flown.calendar
    calendar.timeZone = TimeZone(identifier: "Europe/London") ?? .gmt
    flown.calendar = calendar
    #expect(read(.alarmSet, flown)[0] == "Set your own alarm for 7:00 am.")
  }

  @Test func withNoPlanToReadItNeverSaysThereIsNone() {
    for hour in [9, 1] {
      var now = at(hour, 14, alarm: .init(7))
      now.plan = nil
      // iPhone still lists it.
      #expect(read(.alarmSet, now)[0] == "Alarm on")
      now.facts[.alarmsHeld] = nil
      #expect(read(.alarmSet, now)[0] == "Set your own alarm.")
    }
  }

  @Test func rightAfterChoosingItNeverSaysNoAlarm() {
    let now = at(9)
    var state = Mornings.State()
    _ = Mornings.tap(.choose("wake", "same"), on: .alarmTime, &state, now)
    let waiting = read(.alarmSet, now, state)
    #expect(waiting == ["Set your own alarm for 7:00 am.", "OK", "Choose a wake-up time"])
    // It's called a refusal only once iPhone has answered.
    var later = at(9, 1, alarm: .init(7), holds: false)
    later.facts[.alarmsHeld] = Fact(.init(rings: []), source: .told, asOf: later.now)
    #expect(read(.alarmSet, later, state)[1] == "iPhone didn’t set this one.")
    #expect(read(.alarmSet, now)[0] == "No alarm")
  }

  @Test(arguments: People.all)
  func alarmOnIsOnlySaidWhenIPhoneHoldsIt(_ person: Person) {
    let then = at(1, 14).now
    let states: [LockState?] = [
      nil, .broken(.accessOff), .skipped, .paused(.ill, until: nil), .away, .due,
      .locked(Locked(since: then)), .unlocked(.urgent, locksAgain: then + 300),
    ]
    for (hour, state) in [7, 12, 18, 21, 1].flatMap({ hour in states.map { (hour, $0) } }) {
      for allowed in [nil, true, false] {
        for holds in [true, false] {
          let now = at(
            hour, 14, alarm: person.awake, person: person, state: state, allowed: allowed,
            holds: holds)
          let isOn = holds && allowed != false
          for page in EveryPage(Mornings.self, at: now).pages {
            #expect(!page.sentences.contains("Alarm on") || isOn)
          }
          #expect((read(.alarmSet, now)[0] == "Alarm on") == isOn)
        }
      }
    }
  }

  /// These pages show nothing about last night, so they need no line about driving.
  @Test func nothingIsSaidAboutLastNightOrTheLock() {
    var now = at(9, alarm: .init(7))
    now.facts[.lastNightMinutes] = Fact(150, source: .measured(nights: 1), asOf: now.now)
    for page in EveryPage(Mornings.self, at: now).pages {
      for sentence in page.sentences.map({ $0.lowercased() }) {
        for word in ["slept", "last night", "lock"] { #expect(!sentence.contains(word)) }
      }
    }
  }

  @Test func leftOpenAfterTheLockItOnlySaysHowTheAlarmStands() {
    let now = at(1, 14, alarm: .init(7), allowed: false)
    #expect(now.lock.isNight)
    #expect(read(.alarmTime, now) == ["Set your own alarm for 7:00 am.", "OK"])
    // Not a time to work out in the middle of the night.
    let early = at(1, 14, alarm: .init(6, 15), allowed: false)
    #expect(read(.alarmTime, early) == ["Set your own alarm.", "OK"])
  }
}
